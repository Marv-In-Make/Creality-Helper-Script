#!/bin/sh

# Instantanés automatiques des fichiers de configuration principaux.
#
# Avant chaque action de menu qui peut modifier la configuration, menu_loop
# appelle snapshot_configs. Les SNAPSHOT_KEEP derniers instantanés sont gardés
# dans $SNAPSHOT_FOLDER et peuvent être restaurés depuis le menu Backup & Restore.

set -e

SNAPSHOT_KEEP=10
SNAPSHOT_FILES="printer.cfg moonraker.conf gcode_macro.cfg"
LAST_SNAPSHOT=""

# Vrai si l'action peut modifier la configuration Klipper / Moonraker.
function action_needs_snapshot() {
  case "$1" in
    install_*|remove_*|restore_*|prevent_*|allow_*|enable_*|disable_*|printing_gcode_from_folder) return 0;;
    *) return 1;;
  esac
}

# Liste des fichiers de SNAPSHOT_FILES présents dans le dossier de config.
function snapshot_existing_files() {
  local f list=""
  for f in $SNAPSHOT_FILES; do
    [ -f "$KLIPPER_CONFIG_FOLDER/$f" ] && list="$list $f"
  done
  echo "$list"
}

# Crée un instantané. $1 : libellé (nom de l'action), sans espace.
# Ne bloque jamais l'action : en cas d'échec, un avertissement est affiché.
function snapshot_configs() {
  local label files archive
  label="$(printf '%s' "${1:-manual}" | tr -c 'A-Za-z0-9_-' '_')"
  files="$(snapshot_existing_files)"
  [ -n "$files" ] || return 0
  mkdir -p "$SNAPSHOT_FOLDER" || return 0
  archive="$SNAPSHOT_FOLDER/$(date +%Y%m%d-%H%M%S)-${label}.tar.gz"
  # shellcheck disable=SC2086 # liste de fichiers volontairement découpée
  if tar -czf "$archive" -C "$KLIPPER_CONFIG_FOLDER" $files 2>/dev/null; then
    LAST_SNAPSHOT="$archive"
    prune_snapshots
  else
    rm -f "$archive"
    echo -e "${darkred} Warning: configuration snapshot failed, continuing anyway.${white}"
  fi
  return 0
}

function prune_snapshots() {
  local old
  # shellcheck disable=SC2012 # noms de fichiers maîtrisés (date-action.tar.gz)
  for old in $(ls -1t "$SNAPSHOT_FOLDER"/*.tar.gz 2>/dev/null | tail -n +$((SNAPSHOT_KEEP + 1))); do
    rm -f "$old"
  done
}

# Affiche les instantanés, du plus récent au plus ancien.
function list_snapshots() {
  # shellcheck disable=SC2012
  ls -1t "$SNAPSHOT_FOLDER"/*.tar.gz 2>/dev/null || true
}

function restore_config_snapshot_message() {
  top_line
  title 'Restore automatic configuration snapshot' "${yellow}"
  inner_line
  hr
  printf ' │ %s%-63s%s│\n' "$cyan" "printer.cfg, moonraker.conf and gcode_macro.cfg are saved" "$white"
  printf ' │ %s%-63s%s│\n' "$cyan" "before each action that changes the configuration." "$white"
  printf ' │ %s%-63s%s│\n' "$cyan" "The last ${SNAPSHOT_KEEP} snapshots are kept." "$white"
  hr
  bottom_line
}

function restore_config_snapshot() {
  # $1 (optionnel) : numéro de l'instantané, pour un usage non interactif.
  local preset="${1:-}"
  restore_config_snapshot_message
  local snapshots count choice selected i s
  snapshots="$(list_snapshots)"
  if [ -z "$snapshots" ]; then
    error_msg "No configuration snapshot available yet!"
    return 0
  fi
  count="$(echo "$snapshots" | wc -l | tr -d ' ')"
  i=0
  for s in $snapshots; do
    i=$((i + 1))
    echo -e "   ${yellow}${i}${white}) $(basename "$s" .tar.gz)"
  done
  echo
  while true; do
    if [ -n "$preset" ]; then
      choice="$preset"
      case "$choice" in
        ''|*[!0-9]*) error_msg "Invalid snapshot number: $choice"; return 1;;
      esac
      if [ "$choice" -lt 1 ] || [ "$choice" -gt "$count" ]; then
        error_msg "Invalid snapshot number: $choice"
        return 1
      fi
      break
    fi
    read -r -p " ${white}Snapshot to restore (${yellow}1${white}-${yellow}${count}${white}, ${yellow}c${white} to cancel): ${yellow}" choice
    case "$choice" in
      C|c)
        error_msg "Restoration canceled!"
        return 0;;
      ''|*[!0-9]*)
        error_msg "Please select a correct choice!";;
      *)
        if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
          break
        fi
        error_msg "Please select a correct choice!";;
    esac
  done
  selected="$(echo "$snapshots" | sed -n "${choice}p")"
  # Copie de travail : l'instantané « before-restore » peut faire tourner la rotation.
  local work="/tmp/helper-snapshot-restore.tar.gz"
  cp "$selected" "$work"
  echo -e "${white}"
  echo -e "Info: Saving current configuration before restoring..."
  snapshot_configs "before-restore"
  echo -e "Info: Restoring $(basename "$selected" .tar.gz)..."
  restore_snapshot_file "$work"
  rm -f "$work"
  ok_msg "Configuration snapshot has been restored successfully!"
}

# Restaure une archive d'instantané puis redémarre Klipper.
function restore_snapshot_file() {
  tar -xzf "$1" -C "$KLIPPER_CONFIG_FOLDER"
  echo -e "Info: Restarting Klipper service..."
  restart_klipper
}

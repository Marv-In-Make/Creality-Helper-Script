#!/bin/sh

# Moteur de menu générique.
#
# Un menu est décrit par une fonction « catalogue » (voir catalog.sh) qui appelle
# menu_section / menu_gap / menu_item / menu_status pour remplir MENU_ITEMS.
# Le moteur numérote les entrées, dessine le cadre et exécute l'action choisie
# après avoir appelé son garde optionnel can_<action> (voir guards.sh).
#
# Format interne de MENU_ITEMS (une entrée par ligne, champs séparés par « | ») :
#   S|<sous-titre>                 sous-titre de section
#   H                              ligne vide
#   I|<verbe>|<libellé>|<action>   entrée numérotée qui exécute <action>
#   T|<libellé>|<test>|<argument>  ligne d'état (menu Information)

set -e

MENU_ITEMS=""

# Vrai si le modèle détecté fait partie de la liste passée en arguments.
# Un modèle inconnu se comporte comme le CR-10 SE (comportement historique).
function is_model() {
  local current="${model:-10SE}"
  local candidate
  for candidate in "$@"; do
    [ "$candidate" = "$current" ] && return 0
  done
  return 1
}

function menu_reset() {
  MENU_ITEMS=""
}

function menu_section() {
  MENU_ITEMS="${MENU_ITEMS}S|$1
"
}

function menu_gap() {
  MENU_ITEMS="${MENU_ITEMS}H
"
}

function menu_item() {
  MENU_ITEMS="${MENU_ITEMS}I|$1|$2|$3
"
}

function menu_status() {
  MENU_ITEMS="${MENU_ITEMS}T|$1|$2|$3
"
}

function status_dir() {
  if [ -d "$1" ]; then echo -e "${green}✓"; else echo -e "${red}✗"; fi
}

function status_file() {
  if [ -f "$1" ]; then echo -e "${green}✓"; else echo -e "${red}✗"; fi
}

function status_cfg_section() {
  if [ -f "$MOONRAKER_CFG" ] && grep -q "\[$1\]" "$MOONRAKER_CFG"; then
    echo -e "${green}✓"
  else
    echo -e "${red}✗"
  fi
}

function menu_item_count() {
  printf '%s' "$MENU_ITEMS" | grep -c '^I|' || true
}

# Affiche l'action associée au numéro $1, rien si le numéro est invalide.
function menu_action_for() {
  local wanted="$1"
  case "$wanted" in
    ''|*[!0-9]*) return 0;;
  esac
  printf '%s' "$MENU_ITEMS" | awk -F'|' -v n="$wanted" '
    $1 == "I" { i++; if (i == n) { print $4; exit } }'
}

function menu_draw() {
  local menu_title="$1"
  local width=1
  [ "$(menu_item_count)" -gt 9 ] && width=2
  top_line
  title "[ ${menu_title} ]" "${yellow}"
  inner_line
  hr
  local n=0 kind f2 f3 f4
  while IFS='|' read -r kind f2 f3 f4; do
    case "$kind" in
      S) subtitle "•${f2}:";;
      H) hr;;
      I)
        n=$((n + 1))
        menu_option "$(printf "%${width}d" "$n")" "$f2" "$f3";;
      T) info_line "$("$f3" "$f4")" "$f2";;
    esac
  done <<EOF
$MENU_ITEMS
EOF
  hr
  inner_line
  hr
  bottom_menu_option 'b' 'Back to [Main Menu]' "${yellow}"
  bottom_menu_option 'q' 'Exit' "${darkred}"
  hr
  version_line "$(get_script_version)"
  bottom_line
}

# Exécute le garde can_<action> s'il existe. Retourne 1 (après avoir affiché
# la raison) si l'action ne peut pas être lancée.
function menu_guard() {
  local guard="can_$1"
  if type "$guard" >/dev/null 2>&1; then
    "$guard"
  else
    return 0
  fi
}

# Boucle d'un sous-menu. Retourne au menu principal sur « b ».
#   $1 : titre affiché (ex. « INSTALL MENU »)
#   $2 : fonction catalogue qui remplit MENU_ITEMS
function menu_loop() {
  local menu_title="$1"
  local catalog="$2"
  local opt action
  clear
  menu_reset
  "$catalog"
  menu_draw "$menu_title"
  while true; do
    read -r -p " ${white}Type your choice and validate with Enter: ${yellow}" opt
    case "$opt" in
      B|b) return 0;;
      Q|q) clear; exit 0;;
    esac
    action="$(menu_action_for "$opt")"
    if [ -z "$action" ]; then
      error_msg "Please select a correct choice!"
      continue
    fi
    # Le garde est évalué en condition ; l'action, elle, est appelée hors condition
    # pour que « set -e » interrompe toujours une installation qui échoue.
    menu_guard "$action" || continue
    clear
    perform_action "$action"
    menu_reset
    "$catalog"
    menu_draw "$menu_title"
  done
}

# Exécute une action déjà autorisée par son garde.
# Pour les actions qui modifient la configuration : instantané avant, puis
# contrôle de printer.cfg après. Si l'action a introduit une erreur bloquante
# (include introuvable), propose de restaurer l'instantané (automatique avec
# ASSUME_YES=1, utilisé par le mode ligne de commande --yes).
function perform_action() {
  local action="$1" before after
  if ! action_needs_snapshot "$action"; then
    "$action"
    return 0
  fi
  before="$(cfg_errors "$PRINTER_CFG")"
  snapshot_configs "$action"
  "$action"
  after="$(cfg_errors "$PRINTER_CFG")"
  if [ -n "$after" ] && [ "$after" != "$before" ]; then
    offer_rollback "$after"
  fi
  return 0
}

function offer_rollback() {
  local yn
  error_msg "printer.cfg now references missing files, Klipper will not start:"
  echo "$1" | sed 's/^/   - /'
  echo
  if [ -z "$LAST_SNAPSHOT" ] || [ ! -f "$LAST_SNAPSHOT" ]; then
    error_msg "No snapshot available, please fix printer.cfg manually."
    return 0
  fi
  if [ "${ASSUME_YES:-0}" = "1" ]; then
    yn="y"
  else
    while true; do
      read -r -p " Restore the configuration saved just before this action? (${yellow}y${white}/${yellow}n${white}): ${yellow}" yn
      case "$yn" in
        Y|y|N|n) break;;
        *) error_msg "Please select a correct choice!";;
      esac
    done
  fi
  case "$yn" in
    Y|y)
      restore_snapshot_file "$LAST_SNAPSHOT"
      ok_msg "Configuration restored. Installed files are kept, use the Remove menu to clean them up if needed.";;
    *)
      error_msg "Configuration kept as is. Restore it later from Backup & Restore menu.";;
  esac
}

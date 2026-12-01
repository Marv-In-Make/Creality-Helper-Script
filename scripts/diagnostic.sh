#!/bin/sh

# Diagnostic de l'imprimante et contrôle de la configuration Klipper.
#
# cfg_errors      : problèmes qui empêchent Klipper de démarrer (include introuvable).
# cfg_warnings    : anomalies sans blocage (section déclarée plusieurs fois dans un fichier).
# run_diagnostic  : rapport complet, affiché et enregistré dans le dossier de config
#                   (téléchargeable depuis Fluidd / Mainsail pour demander de l'aide).

set -e

# Chemins des [include ...] d'un fichier, un par ligne (commentaires exclus).
function cfg_includes() {
  [ -f "$1" ] || return 0
  sed -n 's/^[[:space:]]*\[include[[:space:]][[:space:]]*\([^]]*\)\].*/\1/p' "$1" \
    | sed 's/[[:space:]]*$//'
}

# Erreurs bloquantes de $1 et de ses includes (récursif, profondeur 5).
# Une ligne par erreur : « fichier: message ». Sortie vide = aucun problème.
function cfg_errors() {
  local file="$1" depth="${2:-0}" dir inc target
  [ -f "$file" ] || return 0
  [ "$depth" -le 5 ] || return 0
  dir="$(dirname "$file")"
  cfg_includes "$file" | while IFS= read -r inc; do
    [ -n "$inc" ] || continue
    case "$inc" in
      /*) target="$inc";;
      *) target="$dir/$inc";;
    esac
    case "$inc" in
      *'*'*|*'?'*|*'['*)
        # Motif glob : Klipper accepte l'absence de correspondance.
        for match in $target; do
          if [ -f "$match" ]; then cfg_errors "$match" $((depth + 1)); fi
        done;;
      *)
        if [ -f "$target" ]; then
          cfg_errors "$target" $((depth + 1))
        else
          echo "$(basename "$file"): include not found: $inc"
        fi;;
    esac
  done
  return 0
}

# Avertissements : sections présentes plusieurs fois dans un même fichier.
function cfg_warnings() {
  local file="$1"
  [ -f "$file" ] || return 0
  sed -n 's/^\(\[[^]]*\]\).*/\1/p' "$file" | grep -v '^\[include ' | sort | uniq -d \
    | while IFS= read -r section; do
        echo "$(basename "$file"): section declared several times: $section"
      done
  return 0
}

function process_running() {
  # shellcheck disable=SC2009 # pgrep absent de certains firmwares BusyBox
  ps | grep -v grep | grep -q "$1"
}

function diag_line() {
  printf '  %-36s %s\n' "$1" "$2"
}

function diag_report() {
  local state errors warnings latest
  echo "Creality Helper Script - diagnostic"
  echo "Date: $(date '+%Y-%m-%d %H:%M:%S')"
  echo
  echo "[System]"
  diag_line "Helper version" "$(cd "$HELPER_SCRIPT_FOLDER" && git describe HEAD --always --tags 2>/dev/null || echo unknown)"
  diag_line "Model" "${model:-unknown}"
  diag_line "Firmware" "$(jq -r '.sys_version' /usr/data/creality/userdata/config/system_version.json 2>/dev/null || echo N/A)"
  diag_line "Kernel" "$(uname -r)"
  diag_line "Uptime (s)" "$(cut -f1 -d. /proc/uptime 2>/dev/null || echo N/A)"
  diag_line "RAM available (MB)" "$(awk '/^MemAvailable:/ {print int($2/1024)}' /proc/meminfo 2>/dev/null)"
  diag_line "Disk /usr/data" "$(df -h "$USR_DATA" 2>/dev/null | awk 'NR==2 {print $3 " used / " $2 " (" $4 " free)"}')"
  echo
  echo "[Services]"
  for svc in klippy.py moonraker nginx; do
    if process_running "$svc"; then diag_line "$svc" "running"; else diag_line "$svc" "NOT RUNNING"; fi
  done
  state="$(curl -s -m 5 localhost:7125/server/info 2>/dev/null | jq -r '.result.klippy_state' 2>/dev/null || true)"
  diag_line "Klipper state (API)" "${state:-unreachable}"
  echo
  echo "[Configuration]"
  errors="$(cfg_errors "$PRINTER_CFG")"
  warnings="$(cfg_warnings "$PRINTER_CFG")"
  if [ -z "$errors" ] && [ -z "$warnings" ]; then
    echo "  No problem detected in printer.cfg"
  fi
  [ -z "$errors" ] || echo "$errors" | sed 's/^/  ERROR   /'
  [ -z "$warnings" ] || echo "$warnings" | sed 's/^/  WARNING /'
  echo
  echo "[Installed features]"
  menu_reset
  info_catalog
  printf '%s' "$MENU_ITEMS" | awk -F'|' '$1 == "T" {print $2 "|" $3 "|" $4}' \
    | while IFS='|' read -r label fn arg; do
        case "$("$fn" "$arg")" in
          *✓*) diag_line "$label" "yes";;
          *) diag_line "$label" "no";;
        esac
      done
  echo
  echo "[Configuration snapshots]"
  diag_line "Count" "$(list_snapshots | grep -c . || true)"
  latest="$(list_snapshots | head -n 1)"
  diag_line "Latest" "$( [ -n "$latest" ] && basename "$latest" .tar.gz || echo none)"
  echo
  echo "[Last errors in klippy.log]"
  if [ -f "$KLIPPY_LOG" ]; then
    grep -iE 'error|exception' "$KLIPPY_LOG" | tail -n 5 | sed 's/^/  /' || true
  else
    echo "  klippy.log not found"
  fi
}

function run_diagnostic() {
  local report="$KLIPPER_CONFIG_FOLDER/helper-diagnostic.txt"
  if [ -d "$KLIPPER_CONFIG_FOLDER" ]; then
    diag_report > "$report"
    cat "$report"
    ok_msg "Report saved to ${yellow}${report}${green} (downloadable from Fluidd / Mainsail)."
  else
    diag_report
  fi
}

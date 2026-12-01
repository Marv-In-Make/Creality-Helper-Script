#!/bin/sh

# Mode ligne de commande : helper <commande> [arguments]
# Sans argument, helper.sh lance les menus interactifs habituels.

set -e

function cli_usage() {
  cat <<EOF
Usage: helper [command] [options]

Without command, the interactive menu is started.

Commands:
  list                    List features available for this printer (id and name)
  status                  Show installed features
  install <id> [-y]       Install a feature (-y: answer yes to confirmations)
  remove <id> [-y]        Remove a feature (-y: answer yes to confirmations)
  diag                    Run diagnostic and save report in the config folder
  snapshot                Take a configuration snapshot now
  snapshots               List configuration snapshots (most recent first)
  restore <number>        Restore configuration snapshot <number> (see snapshots)
  version                 Show script version
  help                    Show this help

Examples:
  helper install kamp -y
  helper remove buzzer_support
  helper restore 1
EOF
}

# Identifiants des fonctionnalités disponibles pour le modèle (sans préfixe).
function cli_feature_ids() {
  menu_reset
  install_catalog
  printf '%s' "$MENU_ITEMS" | awk -F'|' '$1 == "I" {sub(/^install_/, "", $4); print $4 "|" $3}'
}

function cli_list() {
  echo "Features available for model ${model:-unknown}:"
  cli_feature_ids | while IFS='|' read -r id label; do
    printf '  %-32s %s\n' "$id" "$label"
  done
}

function cli_status() {
  menu_reset
  info_catalog
  printf '%s' "$MENU_ITEMS" | awk -F'|' '$1 == "T" {print $2 "|" $3 "|" $4}' \
    | while IFS='|' read -r label fn arg; do
        case "$("$fn" "$arg")" in
          *✓*) printf '  [x] %s\n' "$label";;
          *) printf '  [ ] %s\n' "$label";;
        esac
      done
}

# Répond automatiquement « y » aux confirmations des modules.
function cli_assume_yes() {
  ASSUME_YES=1
  install_msg() { eval "$2=y"; }
  remove_msg() { eval "$2=y"; }
  restore_msg() { eval "$2=y"; }
  backup_msg() { eval "$2=y"; }
  restart_msg() { eval "$2=y"; }
}

# $1 : install / remove   $2 : identifiant   $3 : option -y éventuelle
function cli_feature_action() {
  local verb="$1" id="$2" action
  if [ -z "$id" ]; then
    error_msg "Missing feature id. Use 'helper list' to see available ids."
    return 1
  fi
  case "$id" in
    *[!a-z0-9_]*)
      error_msg "Invalid feature id: $id"
      return 1;;
  esac
  if ! cli_feature_ids | cut -d'|' -f1 | grep -qx "$id"; then
    error_msg "Unknown feature '$id' for model ${model:-unknown}. Use 'helper list'."
    return 1
  fi
  case "${3:-}" in
    -y|--yes) cli_assume_yes;;
    '') ;;
    *) error_msg "Unknown option: $3"; return 1;;
  esac
  action="${verb}_${id}"
  menu_guard "$action" || return 1
  perform_action "$action"
}

function cli_main() {
  local cmd="${1:-help}"
  [ "$#" -gt 0 ] && shift
  case "$cmd" in
    list) cli_list;;
    status) cli_status;;
    install|remove) cli_feature_action "$cmd" "${1:-}" "${2:-}";;
    diag|diagnostic) run_diagnostic;;
    snapshot)
      snapshot_configs "manual"
      if [ -n "$LAST_SNAPSHOT" ]; then
        ok_msg "Snapshot saved: $LAST_SNAPSHOT"
      else
        error_msg "Nothing to save (configuration files not found)."
        return 1
      fi;;
    snapshots)
      list_snapshots | awk '{n++; sub(".*/", ""); sub(/\.tar\.gz$/, ""); printf "  %d) %s\n", n, $0}';;
    restore)
      if [ -z "${1:-}" ]; then
        error_msg "Missing snapshot number. Use 'helper snapshots' to list them."
        return 1
      fi
      restore_config_snapshot "$1";;
    version) (cd "$HELPER_SCRIPT_FOLDER" && git describe HEAD --always --tags 2>/dev/null || echo unknown);;
    help|-h|--help) cli_usage;;
    *)
      error_msg "Unknown command: $cmd"
      cli_usage
      return 1;;
  esac
}

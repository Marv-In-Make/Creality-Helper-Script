#!/bin/sh

set -e

# Installe le service de réinitialisation usine s'il est absent.
function install_factoryreset_service() {
  if [ ! -f /etc/init.d/S58factoryreset ]; then
    cp "${HELPER_SCRIPT_FOLDER}"/files/services/S58factoryreset /etc/init.d/S58factoryreset
    chmod 755 /etc/init.d/S58factoryreset
  fi
}

# Code modèle à partir de la sortie de get_sn_mac.sh (vide si inconnu).
function model_from_id() {
  case "$(echo "$1" | tr '[:lower:]' '[:upper:]')" in
    *K1*) echo "K1";;
    *F001*|*F002*) echo "3V3";;
    *F005*) echo "3KE";;
    *F003*) echo "10SE";;
    *F004*) echo "E5M";;
  esac
}

function detect_model() {
  local raw
  raw="$(/usr/bin/get_sn_mac.sh model 2>&1 || true)"
  model="$(model_from_id "$raw")"
}

function get_script_version() {
  local version
  cd "${HELPER_SCRIPT_FOLDER}"
  version="$(git describe HEAD --always --tags | sed 's/-.*//')"
  echo "${cyan}${version}${white}"
}

function version_line() {
  local content="$1"
  local content_length="${#content}"
  local width=$((75))
  local padding_length=$((width - content_length - 3))
  printf " │ %*s%s%s\n" $padding_length '' "$content" " │"
}

function script_title() {
  local title
  if [ "$model" = "K1" ]; then
    title="K1 SERIES"
  elif [ "$model" = "3V3" ]; then
    title="ENDER-3 V3 SERIES"
  elif [ "$model" = "3KE" ]; then
    title="ENDER-3 V3 KE"
  elif [ "$model" = "10SE" ]; then
    title="CR-10 SE"
  elif [ "$model" = "E5M" ]; then
    title="Ender-5 MAX"
  else
    title="PRINTERS"
  fi
  echo "${title}"
}

function main_menu_ui() {
  top_line
  title "• HELPER SCRIPT FOR CREALITY $(script_title) •" "${blue}"
  title "Copyright © Cyril Guislain (Guilouz)" "${white}"
  inner_line
  title "/!\\ ONLY USE THIS SCRIPT WITH LATEST FIRMWARE VERSION /!\\" "${darkred}"
  inner_line
  hr
  main_menu_option '1' '[Install]' 'Menu'
  main_menu_option '2' '[Remove]' 'Menu'
  main_menu_option '3' '[Customize]' 'Menu'
  main_menu_option '4' '[Backup & Restore]' 'Menu'
  main_menu_option '5' '[Tools]' 'Menu'
  main_menu_option '6' '[Information]' 'Menu'
  main_menu_option '7' '[System]' 'Menu'
  hr
  inner_line
  hr
  bottom_menu_option 'q' 'Exit' "${darkred}"
  hr
  version_line "$(get_script_version)"
  bottom_line
}

function main_menu() {
  local main_menu_opt
  clear
  main_menu_ui
  while true; do
    read -r -p "${white} Type your choice and validate with Enter: ${yellow}" main_menu_opt
    case "${main_menu_opt}" in
      1) menu_loop 'INSTALL MENU' install_catalog;;
      2) menu_loop 'REMOVE MENU' remove_catalog;;
      3) menu_loop 'CUSTOMIZE MENU' customize_catalog;;
      4) backup_restore_menu;;
      5) menu_loop 'TOOLS MENU' tools_catalog;;
      6) menu_loop 'INFORMATION MENU' info_catalog;;
      7) system_menu;;
      Q|q)
         clear; exit 0;;
      *)
         error_msg "Please select a correct choice!"
         continue;;
    esac
    clear
    main_menu_ui
  done
}

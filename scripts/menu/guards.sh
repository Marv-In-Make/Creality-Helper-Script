#!/bin/sh

# Gardes des actions de menu.
#
# can_<action> est appelé par menu_loop avant <action>. Il retourne 0 si l'action
# peut être lancée, sinon il affiche la raison et retourne 1.
# Une action sans garde est toujours lancée.

set -e

# ---------------------------------------------------------------------------
# Prérequis communs
# ---------------------------------------------------------------------------

function moonraker_label() {
  if is_model 3V3; then echo "Updated Moonraker"; else echo "Moonraker and Nginx"; fi
}

function need_msg() {
  if is_model 3V3; then
    error_msg "$1 is needed, please install it first!"
  else
    error_msg "$1 are needed, please install them first!"
  fi
}

# Moonraker (et Nginx hors Ender-3 V3) doivent être présents.
function require_moonraker_nginx() {
  if is_model 3V3; then
    [ -d "$MOONRAKER_FOLDER" ] && return 0
  else
    { [ -d "$MOONRAKER_FOLDER" ] || [ -d "$NGINX_FOLDER" ]; } && return 0
  fi
  need_msg "$(moonraker_label)"
  return 1
}

# Le dossier Moonraker doit être présent.
function require_moonraker() {
  [ -d "$MOONRAKER_FOLDER" ] && return 0
  need_msg "$(moonraker_label)"
  return 1
}

function require_webui() {
  { [ -d "$FLUIDD_FOLDER" ] || [ -d "$MAINSAIL_FOLDER" ]; } && return 0
  error_msg "$(webui_prefix)Fluidd or Mainsail is needed, please install one of them first!"
  return 1
}

function require_entware() {
  [ -f "$ENTWARE_FILE" ] && return 0
  error_msg "Entware is needed, please install it first!"
  return 1
}

function require_shell_command() {
  [ -f "$KLIPPER_SHELL_FILE" ] && return 0
  error_msg "Klipper Gcode Shell Command is needed, please install it first!"
  return 1
}

# Teste un chemin : $1 vaut -d (dossier) ou -f (fichier), $2 est le chemin.
function path_exists() {
  case "$1" in
    -d) [ -d "$2" ];;
    -f) [ -f "$2" ];;
    *) return 1;;
  esac
}

# Échoue avec « <libellé> is/are already installed! » si le chemin existe.
#   $1 : -d ou -f   $2 : chemin   $3 : libellé   $4 : is / are (défaut : is)
function require_absent() {
  if path_exists "$1" "$2"; then
    error_msg "$3 ${4:-is} already installed!"
    return 1
  fi
  return 0
}

# Échoue avec « <libellé> is/are not installed! » si le chemin n'existe pas.
function require_present() {
  if ! path_exists "$1" "$2"; then
    error_msg "$3 ${4:-is} not installed!"
    return 1
  fi
  return 0
}

# Refuse de retirer $1 tant qu'un module qui en dépend est installé.
#   $1 : libellé du prérequis, puis paires « -d|-f chemin libellé »
function require_no_dependents() {
  local base="$1"
  shift
  while [ "$#" -ge 3 ]; do
    if path_exists "$1" "$2"; then
      error_msg "$base is needed to use $3, please uninstall it first!"
      return 1
    fi
    shift 3
  done
  return 0
}

function creality_web_removed_msg() {
  error_msg "Creality Web Interface is removed!"
  echo -e " ${darkred}Please restore Creality Web Interface first if you want to remove $1.${white}"
  echo
}

# ---------------------------------------------------------------------------
# Menu Install
# ---------------------------------------------------------------------------

function can_install_moonraker_nginx() {
  require_absent -d "$MOONRAKER_FOLDER" "Moonraker and Nginx" are
}

function can_install_moonraker_3v3() {
  require_absent -d "$MOONRAKER_FOLDER" "Updated Moonraker"
}

function can_install_fluidd() {
  require_absent -d "$FLUIDD_FOLDER" "Fluidd" && require_moonraker_nginx
}

function can_install_fluidd_3v3() {
  require_absent -d "$FLUIDD_FOLDER" "Updated Fluidd" && require_moonraker
}

function can_install_mainsail() {
  require_absent -d "$MAINSAIL_FOLDER" "Mainsail" && require_moonraker_nginx
}

function can_install_entware() {
  require_absent -f "$ENTWARE_FILE" "Entware"
}

function can_install_gcode_shell_command() {
  require_absent -f "$KLIPPER_SHELL_FILE" "Klipper Gcode Shell Command"
}

function can_install_kamp() {
  require_absent -d "$KAMP_FOLDER" "Klipper Adaptive Meshing & Purging"
}

function can_install_buzzer_support() {
  require_absent -f "$BUZZER_FILE" "Buzzer Support" && require_shell_command
}

function can_install_nozzle_cleaning_fan_control() {
  require_absent -d "$NOZZLE_CLEANING_FOLDER" "Nozzle Cleaning Fan Control"
}

function can_install_fans_control_macros() {
  require_absent -f "$FAN_CONTROLS_FILE" "Fans Control Macros" are
}

function can_install_improved_shapers() {
  require_absent -d "$IMP_SHAPERS_FOLDER" "Improved Shapers Calibrations" are || return 1
  if [ -d "$GUPPY_SCREEN_FOLDER" ]; then
    error_msg "Guppy Screen already has these features!"
    return 1
  fi
  require_shell_command
}

function can_install_useful_macros() {
  require_absent -f "$USEFUL_MACROS_FILE" "Useful Macros" are && require_shell_command
}

function can_install_save_zoffset_macros() {
  require_absent -f "$SAVE_ZOFFSET_FILE" "Save Z-Offset Macros" are
}

function can_install_screws_tilt_adjust() {
  require_absent -f "$SCREWS_ADJUST_FILE" "Screws Tilt Adjust Support"
}

function can_install_m600_support() {
  require_absent -f "$M600_SUPPORT_FILE" "M600 Support"
}

function can_install_git_backup() {
  require_absent -f "$GIT_BACKUP_FILE" "Git Backup" && require_entware && require_shell_command
}

function can_install_moonraker_timelapse() {
  require_absent -f "$TIMELAPSE_FILE" "Moonraker Timelapse" && require_entware
}

function can_install_camera_settings_control() {
  require_absent -f "$CAMERA_SETTINGS_FILE" "$(camera_settings_label)" || return 1
  if is_model K1 E5M; then
    if v4l2-ctl --list-devices | grep -q 'CCX2F3299' && [ ! -f "$INITD_FOLDER"/S50usb_camera ]; then
      error_msg "This is not compatible with the new hardware version of the camera!"
      return 1
    fi
  elif ! v4l2-ctl --list-devices | grep -q 'CCX2F3298'; then
    error_msg "Nebula camera not detected, please plug it in!"
    return 1
  fi
  require_shell_command
}

function can_install_usb_camera() {
  require_absent -f "$USB_CAMERA_FILE" "Camera USB Support" || return 1
  if ! is_model K1 E5M && v4l2-ctl --list-devices | grep -qE 'CREALITY|CCX2F3298'; then
    error_msg "It looks like you are using a Creality camera and it's not compatible!"
    return 1
  fi
  require_entware
}

function can_install_octoeverywhere() {
  require_moonraker && require_webui && require_entware
}

function can_install_moonraker_obico() {
  require_moonraker && require_webui && require_entware
}

function can_install_guppyflo() {
  require_moonraker_nginx
}

function can_install_mobileraker_companion() {
  require_absent -d "$MOBILERAKER_COMPANION_FOLDER" "Mobileraker Companion" \
    && require_moonraker && require_webui && require_entware
}

function can_install_octoapp_companion() {
  require_absent -d "$OCTOAPP_COMPANION_FOLDER" "OctoApp Companion" \
    && require_moonraker && require_webui && require_entware
}

function can_install_simplyprint() {
  if grep -q "\[simplyprint\]" "$MOONRAKER_CFG"; then
    error_msg "SimplyPrint is already installed!"
    return 1
  fi
  require_moonraker && require_webui
}

# ---------------------------------------------------------------------------
# Menu Remove
# ---------------------------------------------------------------------------

function can_remove_moonraker_nginx() {
  if [ ! -d "$MOONRAKER_FOLDER" ] && [ ! -d "$NGINX_FOLDER" ]; then
    error_msg "Moonraker and Nginx are not installed!"
    return 1
  fi
  if [ -d "$GUPPY_SCREEN_FOLDER" ]; then
    error_msg "Moonraker is needed to use Guppy Screen, please uninstall it first!"
    return 1
  fi
  return 0
}

function can_remove_moonraker_3v3() {
  require_present -d "$MOONRAKER_FOLDER" "Updated Moonraker" || return 1
  if [ -d "$GUPPY_SCREEN_FOLDER" ]; then
    error_msg "Updated Moonraker is needed to use Guppy Screen, please uninstall it first!"
    return 1
  fi
  return 0
}

function can_remove_fluidd() {
  require_present -d "$FLUIDD_FOLDER" "Fluidd" || return 1
  if [ ! -f "$CREALITY_WEB_FILE" ] && [ ! -d "$MAINSAIL_FOLDER" ]; then
    creality_web_removed_msg "Fluidd"
    return 1
  fi
  return 0
}

function can_remove_fluidd_3v3() {
  require_present -d "$FLUIDD_FOLDER" "Updated Fluidd" || return 1
  if [ ! -f "$CREALITY_WEB_FILE" ] && [ ! -d "$MAINSAIL_FOLDER" ]; then
    creality_web_removed_msg "Updated Fluidd"
    return 1
  fi
  return 0
}

function can_remove_mainsail() {
  require_present -d "$MAINSAIL_FOLDER" "Mainsail" || return 1
  if [ ! -f "$CREALITY_WEB_FILE" ] && [ ! -d "$FLUIDD_FOLDER" ]; then
    creality_web_removed_msg "Mainsail"
    return 1
  fi
  return 0
}

function can_remove_entware() {
  require_present -f "$ENTWARE_FILE" "Entware" && require_no_dependents "Entware" \
    -f "$TIMELAPSE_FILE" "Moonraker Timelapse" \
    -f "$GIT_BACKUP_FILE" "Git Backup" \
    -d "$OCTOEVERYWHERE_FOLDER" "OctoEverywhere" \
    -d "$MOONRAKER_OBICO_FOLDER" "Moonraker Obico" \
    -f "$USB_CAMERA_FILE" "USB Camera Support"
}

function can_remove_gcode_shell_command() {
  require_present -f "$KLIPPER_SHELL_FILE" "Klipper Gcode Shell Command" \
    && require_no_dependents "Klipper Gcode Shell Command" \
      -f "$BUZZER_FILE" "Buzzer Support" \
      -f "$CAMERA_SETTINGS_FILE" "$(camera_settings_label)" \
      -d "$GUPPY_SCREEN_FOLDER" "Guppy Screen" \
      -d "$IMP_SHAPERS_FOLDER" "Improved Shapers Calibrations" \
      -f "$GIT_BACKUP_FILE" "Git Backup" \
      -f "$USEFUL_MACROS_FILE" "Useful Macros"
}

function can_remove_kamp() {
  require_present -d "$KAMP_FOLDER" "Klipper Adaptive Meshing & Purging"
}

function can_remove_buzzer_support() {
  require_present -f "$BUZZER_FILE" "Buzzer Support"
}

function can_remove_nozzle_cleaning_fan_control() {
  require_present -d "$NOZZLE_CLEANING_FOLDER" "Nozzle Cleaning Fan Control"
}

function can_remove_fans_control_macros() {
  require_present -f "$FAN_CONTROLS_FILE" "Fans Control Macros" are
}

function can_remove_improved_shapers() {
  require_present -d "$IMP_SHAPERS_FOLDER" "Improved Shapers Calibrations" are
}

function can_remove_useful_macros() {
  require_present -f "$USEFUL_MACROS_FILE" "Useful Macros" are
}

function can_remove_save_zoffset_macros() {
  require_present -f "$SAVE_ZOFFSET_FILE" "Save Z-Offset Macros" are
}

function can_remove_screws_tilt_adjust() {
  require_present -f "$SCREWS_ADJUST_FILE" "Screws Tilt Adjust Support"
}

function can_remove_m600_support() {
  require_present -f "$M600_SUPPORT_FILE" "M600 Support"
}

function can_remove_git_backup() {
  require_present -f "$GIT_BACKUP_FILE" "Git Backup"
}

function can_remove_moonraker_timelapse() {
  require_present -f "$TIMELAPSE_FILE" "Moonraker Timelapse"
}

function can_remove_camera_settings_control() {
  require_present -f "$CAMERA_SETTINGS_FILE" "$(camera_settings_label)"
}

function can_remove_usb_camera() {
  require_present -f "$USB_CAMERA_FILE" "USB Camera Support"
}

function can_remove_octoeverywhere() {
  require_present -d "$OCTOEVERYWHERE_FOLDER" "OctoEverywhere"
}

function can_remove_moonraker_obico() {
  require_present -d "$MOONRAKER_OBICO_FOLDER" "Moonraker Obico"
}

function can_remove_guppyflo() {
  require_present -d "$GUPPYFLO_FOLDER" "GuppyFLO"
}

function can_remove_mobileraker_companion() {
  require_present -d "$MOBILERAKER_COMPANION_FOLDER" "Mobileraker Companion"
}

function can_remove_octoapp_companion() {
  require_present -d "$OCTOAPP_COMPANION_FOLDER" "OctoApp Companion"
}

function can_remove_simplyprint() {
  if ! grep -q "\[simplyprint\]" "$MOONRAKER_CFG"; then
    error_msg "SimplyPrint is not installed!"
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Menu Customize
# ---------------------------------------------------------------------------

function can_install_custom_boot_display() {
  require_absent -f "$BOOT_DISPLAY_FILE" "Custom Boot Display" || return 1
  if [ ! -d "$BOOT_DISPLAY_FOLDER" ]; then
    error_msg "Please use latest firmware to install Custom Boot Display!"
    return 1
  fi
  return 0
}

function can_remove_custom_boot_display() {
  require_present -f "$BOOT_DISPLAY_FILE" "Custom Boot Display" || return 1
  if [ ! -d "$BOOT_DISPLAY_FOLDER" ]; then
    error_msg "Please use latest firmware to restore Stock Boot Display!"
    return 1
  fi
  return 0
}

function can_remove_creality_web_interface() {
  require_webui || return 1
  if [ ! -f "$CREALITY_WEB_FILE" ]; then
    error_msg "Creality Web Interface is already removed!"
    echo -e " ${darkred}Please restore Creality Web Interface first if you want to change the default Web Interface.${white}"
    echo
    return 1
  fi
  return 0
}

function can_restore_creality_web_interface() {
  if [ -f "$CREALITY_WEB_FILE" ]; then
    error_msg "Creality Web Interface is already present!"
    return 1
  fi
  if [ ! -f "$INITD_FOLDER"/S99start_app ]; then
    error_msg "Guppy Screen need to be removed first to restore Creality Web Interface!"
    return 1
  fi
  return 0
}

function can_install_guppy_screen() {
  require_absent -d "$GUPPY_SCREEN_FOLDER" "Guppy Screen" && require_moonraker_nginx || return 1
  if [ "$(curl -s localhost:7125/server/info | jq .result.klippy_connected)" != "true" ]; then
    error_msg "Moonraker and Klipper do not seem to be functional. Please check this!"
    return 1
  fi
  if [ ! -f /lib/ld-2.29.so ]; then
    error_msg "Make sure you're running latest firmware version!"
    return 1
  fi
  require_shell_command || return 1
  if [ -d "$IMP_SHAPERS_FOLDER" ]; then
    error_msg "Please remove Improved Shapers Calibrations first, Guppy Screen already use it!"
    return 1
  fi
  return 0
}

function can_remove_guppy_screen() {
  require_present -d "$GUPPY_SCREEN_FOLDER" "Guppy Screen"
}

function can_install_creality_dynamic_logos() {
  if [ -f "$FLUIDD_LOGO_FILE" ]; then
    error_msg "Creality Dynamic Logos for Fluidd are already installed!"
    return 1
  fi
  if [ ! -d "$FLUIDD_FOLDER" ]; then
    error_msg "$(webui_prefix)Fluidd is needed, please install it first!"
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Menu Tools
# ---------------------------------------------------------------------------

function can_prevent_updating_klipper_files() {
  if [ -f "$INITD_FOLDER"/disabled.S55klipper_service ]; then
    error_msg "Updating Klipper configuration files is already prevented!"
    return 1
  fi
  return 0
}

function can_allow_updating_klipper_files() {
  if [ ! -f "$INITD_FOLDER"/disabled.S55klipper_service ]; then
    error_msg "Updating Klipper configuration files is already allowed!"
    return 1
  fi
  return 0
}

# Comportement historique : rien ne se passe si gcode.py est absent.
function can_printing_gcode_from_folder() {
  [ -f "$KLIPPER_KLIPPY_FOLDER"/gcode.py ]
}

function can_enable_camera_settings() {
  if grep -q "^\[webcam Camera\]$" "$MOONRAKER_CFG"; then
    error_msg "Camera settings are already enabled in Moonraker!"
    return 1
  fi
  return 0
}

function can_disable_camera_settings() {
  if grep -q "^#\[webcam Camera\]" "$MOONRAKER_CFG"; then
    error_msg "Camera settings are already disabled in Moonraker!"
    return 1
  fi
  return 0
}

function can_restart_nginx_action() {
  if [ ! -d "$NGINX_FOLDER" ]; then
    error_msg "Nginx is not installed!"
    return 1
  fi
  return 0
}

function can_restart_moonraker_action() {
  if [ ! -d "$MOONRAKER_FOLDER" ]; then
    error_msg "Moonraker is not installed!"
    return 1
  fi
  return 0
}

function can_restart_klipper_action() {
  if [ ! -f "$INITD_FOLDER"/S55klipper_service ]; then
    error_msg "Klipper service is not present!"
    return 1
  fi
  return 0
}

function can_update_entware_packages() {
  if [ ! -f "$ENTWARE_FILE" ]; then
    error_msg "Entware is not installed!"
    return 1
  fi
  return 0
}

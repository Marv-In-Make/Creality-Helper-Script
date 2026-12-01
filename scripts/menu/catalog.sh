#!/bin/sh

# Catalogue des menus : quelles entrées existent pour quel modèle.
#
# Ajouter une fonctionnalité : une ligne dans modules_catalog (verbe ignoré,
# il est fourni par le menu Install ou Remove), une ligne dans info_catalog,
# et éventuellement des gardes can_install_<id> / can_remove_<id> dans guards.sh.
# Ajouter un modèle : compléter la détection dans main_menu.sh puis les listes
# de modèles passées à is_model ci-dessous.

set -e

# Libellé de Moonraker/Fluidd : les Ender-3 V3 utilisent une version « Updated ».
function webui_prefix() {
  if is_model 3V3; then echo "Updated "; fi
}

function camera_settings_label() {
  if is_model K1 E5M; then
    echo "Camera Settings Control"
  else
    echo "Nebula Camera Settings Control"
  fi
}

# Liste commune aux menus Install et Remove.
#   $1 : verbe affiché (Install / Remove)
#   $2 : préfixe d'action (install / remove)
function modules_catalog() {
  local verb="$1" act="$2"

  menu_section 'ESSENTIALS'
  if is_model 3V3; then
    menu_item "$verb" 'Updated Moonraker' "${act}_moonraker_3v3"
    menu_item "$verb" 'Updated Fluidd (port 4408)' "${act}_fluidd_3v3"
  else
    menu_item "$verb" 'Moonraker and Nginx' "${act}_moonraker_nginx"
    menu_item "$verb" 'Fluidd (port 4408)' "${act}_fluidd"
  fi
  menu_item "$verb" 'Mainsail (port 4409)' "${act}_mainsail"
  menu_gap

  menu_section 'UTILITIES'
  menu_item "$verb" 'Entware' "${act}_entware"
  menu_item "$verb" 'Klipper Gcode Shell Command' "${act}_gcode_shell_command"
  menu_gap

  menu_section 'IMPROVEMENTS'
  is_model K1 3V3 E5M && menu_item "$verb" 'Klipper Adaptive Meshing & Purging' "${act}_kamp"
  is_model K1 3V3 E5M && menu_item "$verb" 'Buzzer Support' "${act}_buzzer_support"
  is_model K1 E5M && menu_item "$verb" 'Nozzle Cleaning Fan Control' "${act}_nozzle_cleaning_fan_control"
  is_model K1 E5M && menu_item "$verb" 'Fans Control Macros' "${act}_fans_control_macros"
  menu_item "$verb" 'Improved Shapers Calibrations' "${act}_improved_shapers"
  is_model K1 3V3 E5M && menu_item "$verb" 'Useful Macros' "${act}_useful_macros"
  menu_item "$verb" 'Save Z-Offset Macros' "${act}_save_zoffset_macros"
  # Ordre historique conservé : sur 3KE, M600 apparaît avant Screws Tilt Adjust.
  is_model K1 E5M && menu_item "$verb" 'Screws Tilt Adjust Support' "${act}_screws_tilt_adjust"
  is_model K1 3V3 3KE E5M && menu_item "$verb" 'M600 Support' "${act}_m600_support"
  is_model 3KE && menu_item "$verb" 'Screws Tilt Adjust Support' "${act}_screws_tilt_adjust"
  menu_item "$verb" 'Git Backup' "${act}_git_backup"
  menu_gap

  menu_section 'CAMERA'
  menu_item "$verb" 'Moonraker Timelapse' "${act}_moonraker_timelapse"
  menu_item "$verb" "$(camera_settings_label)" "${act}_camera_settings_control"
  menu_item "$verb" 'USB Camera Support' "${act}_usb_camera"
  menu_gap

  menu_section 'REMOTE ACCESS'
  menu_item "$verb" 'OctoEverywhere' "${act}_octoeverywhere"
  menu_item "$verb" 'Moonraker Obico' "${act}_moonraker_obico"
  menu_item "$verb" 'GuppyFLO' "${act}_guppyflo"
  menu_item "$verb" 'Mobileraker Companion' "${act}_mobileraker_companion"
  menu_item "$verb" 'OctoApp Companion' "${act}_octoapp_companion"
  menu_item "$verb" 'SimplyPrint' "${act}_simplyprint"
  return 0
}

function install_catalog() {
  modules_catalog 'Install' 'install'
}

function remove_catalog() {
  modules_catalog 'Remove' 'remove'
}

function customize_catalog() {
  if is_model K1; then
    menu_item 'Install' 'Custom Boot Display' 'install_custom_boot_display'
    menu_item 'Remove' 'Custom Boot Display' 'remove_custom_boot_display'
    menu_gap
  fi
  menu_item 'Remove' 'Creality Web Interface' 'remove_creality_web_interface'
  menu_item 'Restore' 'Creality Web Interface' 'restore_creality_web_interface'
  menu_gap
  menu_item 'Install' 'Guppy Screen' 'install_guppy_screen'
  menu_item 'Remove' 'Guppy Screen' 'remove_guppy_screen'
  menu_gap
  menu_item 'Install' 'Creality Dynamic Logos for Fluidd' 'install_creality_dynamic_logos'
  return 0
}

function tools_catalog() {
  menu_item 'Prevent updating' 'Klipper configuration files' 'prevent_updating_klipper_files'
  menu_item 'Allow updating' 'Klipper configuration files' 'allow_updating_klipper_files'
  is_model K1 3V3 E5M && menu_item 'Fix' 'printing Gcode files from folder' 'printing_gcode_from_folder'
  menu_gap
  menu_item 'Enable' 'camera settings in Moonraker' 'enable_camera_settings'
  menu_item 'Disable' 'camera settings in Moonraker' 'disable_camera_settings'
  menu_gap
  menu_item 'Restart' 'Nginx service' 'restart_nginx_action'
  menu_item 'Restart' 'Moonraker service' 'restart_moonraker_action'
  menu_item 'Restart' 'Klipper service' 'restart_klipper_action'
  menu_gap
  menu_item 'Update' 'Entware packages' 'update_entware_packages'
  menu_gap
  menu_item 'Clear' 'cache' 'clear_cache'
  menu_item 'Clear' 'logs files' 'clear_logs'
  menu_gap
  menu_item 'Restore' 'a previous firmware' 'restore_previous_firmware'
  menu_gap
  menu_item 'Reset' 'factory settings' 'reset_factory_settings'
  menu_gap
  menu_item 'Run' 'diagnostic' 'run_diagnostic'
  return 0
}

function info_catalog() {
  local prefix
  prefix="$(webui_prefix)"

  menu_section 'ESSENTIALS'
  if is_model 3V3; then
    menu_status 'Updated Moonraker' status_dir "$MOONRAKER_FOLDER"
  else
    menu_status 'Moonraker & Nginx' status_dir "$MOONRAKER_FOLDER"
  fi
  menu_status "${prefix}Fluidd" status_dir "$FLUIDD_FOLDER"
  menu_status 'Mainsail' status_dir "$MAINSAIL_FOLDER"
  menu_gap

  menu_section 'UTILITIES'
  menu_status 'Entware' status_file "$ENTWARE_FILE"
  menu_status 'Klipper Gcode Shell Command' status_file "$KLIPPER_SHELL_FILE"
  menu_gap

  menu_section 'IMPROVEMENTS'
  is_model K1 3V3 E5M && menu_status 'Klipper Adaptive Meshing & Purging' status_dir "$KAMP_FOLDER"
  is_model K1 3V3 E5M && menu_status 'Buzzer Support' status_file "$BUZZER_FILE"
  is_model K1 E5M && menu_status 'Nozzle Cleaning Fan Control' status_dir "$NOZZLE_CLEANING_FOLDER"
  is_model K1 E5M && menu_status 'Fans Control Macros' status_file "$FAN_CONTROLS_FILE"
  menu_status 'Improved Shapers Calibrations' status_dir "$IMP_SHAPERS_FOLDER"
  is_model K1 3V3 E5M && menu_status 'Useful Macros' status_file "$USEFUL_MACROS_FILE"
  menu_status 'Save Z-Offset Macros' status_file "$SAVE_ZOFFSET_FILE"
  is_model K1 3KE E5M && menu_status 'Screws Tilt Adjust Support' status_file "$SCREWS_ADJUST_FILE"
  is_model K1 3V3 3KE E5M && menu_status 'M600 Support' status_file "$M600_SUPPORT_FILE"
  menu_status 'Git Backup' status_file "$GIT_BACKUP_FILE"
  menu_gap

  menu_section 'CAMERA'
  menu_status 'Moonraker Timelapse' status_file "$TIMELAPSE_FILE"
  menu_status "$(camera_settings_label)" status_file "$CAMERA_SETTINGS_FILE"
  menu_status 'USB Camera Support' status_file "$USB_CAMERA_FILE"
  menu_gap

  menu_section 'REMOTE ACCESS'
  menu_status 'OctoEverywhere' status_dir "$OCTOEVERYWHERE_FOLDER"
  menu_status 'Obico' status_dir "$MOONRAKER_OBICO_FOLDER"
  menu_status 'GuppyFLO' status_dir "$GUPPYFLO_FOLDER"
  menu_status 'Mobileraker Companion' status_dir "$MOBILERAKER_COMPANION_FOLDER"
  menu_status 'OctoApp Companion' status_dir "$OCTOAPP_COMPANION_FOLDER"
  menu_status 'SimplyPrint' status_cfg_section 'simplyprint'
  menu_gap

  menu_section 'CUSTOMIZATION'
  is_model K1 && menu_status 'Custom Boot Display' status_file "$BOOT_DISPLAY_FILE"
  menu_status 'Creality Web Interface' status_file "$CREALITY_WEB_FILE"
  menu_status 'Guppy Screen' status_dir "$GUPPY_SCREEN_FOLDER"
  menu_status 'Creality Dynamic Logos for Fluidd' status_file "$FLUIDD_LOGO_FILE"
  return 0
}

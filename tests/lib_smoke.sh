#!/bin/sh
# Tests des fonctions communes (téléchargement, instantanés), sans imprimante.
# Usage : busybox sh tests/lib_smoke.sh   (depuis la racine du dépôt ; nécessite curl)

set -e

HELPER_SCRIPT_FOLDER="$(cd "$(dirname "$0")/.." && pwd)"
for script in "${HELPER_SCRIPT_FOLDER}/scripts/"*.sh; do . "${script}"; done
for script in "${HELPER_SCRIPT_FOLDER}/scripts/menu/"*.sh; do . "${script}"; done

model="K1"
set_paths
CURL="curl"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
KLIPPER_CONFIG_FOLDER="$WORK/config"
SNAPSHOT_FOLDER="$WORK/snapshots"
restart_klipper() { :; }

failures=0
fail() { echo "ÉCHEC : $*"; failures=$((failures + 1)); }

# release_url
[ "$(release_url a/b latest x.zip)" = "https://github.com/a/b/releases/latest/download/x.zip" ] || fail "release_url latest"
[ "$(release_url a/b v1 x.zip)" = "https://github.com/a/b/releases/download/v1/x.zip" ] || fail "release_url tag"

# download_file
echo "payload" > "$WORK/src.bin"
sum="$(sha256sum "$WORK/src.bin" | awk '{print $1}')"
download_file "file://$WORK/src.bin" "$WORK/ok.bin" "$sum" >/dev/null 2>&1 || fail "download avec bon SHA-256"
[ -f "$WORK/ok.bin" ] || fail "fichier téléchargé absent"
if download_file "file://$WORK/src.bin" "$WORK/bad.bin" "0000" >/dev/null 2>&1; then fail "SHA-256 faux accepté"; fi
[ ! -f "$WORK/bad.bin" ] && [ ! -f "$WORK/bad.bin.part" ] || fail "fichier rejeté laissé sur disque"
if download_file "file://$WORK/absent.bin" "$WORK/absent.bin" "" >/dev/null 2>&1; then fail "échec HTTP non détecté"; fi

# Instantanés : rotation et restauration
mkdir -p "$KLIPPER_CONFIG_FOLDER"
echo "original" > "$KLIPPER_CONFIG_FOLDER/printer.cfg"
i=0
while [ "$i" -lt 12 ]; do
  i=$((i + 1))
  snapshot_configs "install_test_$i"
done
count="$(list_snapshots | wc -l | tr -d ' ')"
[ "$count" -eq "$SNAPSHOT_KEEP" ] || fail "rotation : $count instantanés au lieu de $SNAPSHOT_KEEP"
echo "cassé" > "$KLIPPER_CONFIG_FOLDER/printer.cfg"
printf '1\n' | restore_config_snapshot >/dev/null 2>&1 || fail "restauration en erreur"
[ "$(cat "$KLIPPER_CONFIG_FOLDER/printer.cfg")" = "original" ] || fail "printer.cfg non restauré"
action_needs_snapshot install_kamp || fail "install_kamp devrait déclencher un instantané"
if action_needs_snapshot clear_cache; then fail "clear_cache ne devrait pas déclencher d'instantané"; fi

[ "$failures" -eq 0 ] || { echo "$failures échec(s)"; exit 1; }
echo "Tous les tests des fonctions communes sont passés."

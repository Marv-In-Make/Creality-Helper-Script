#!/bin/sh
# Test de fumée des menus, sans imprimante.
# Usage : busybox sh tests/menu_smoke.sh   (depuis la racine du dépôt)
#
# Vérifie pour chaque modèle que :
#   1. la détection du modèle reconnaît les identifiants Creality connus ;
#   2. chaque entrée des menus pointe vers une fonction qui existe ;
#   3. chaque ligne du menu Information a un chemin à tester ;
#   4. les menus se dessinent sans erreur.
# Aucune action d'installation n'est exécutée.

set -e

HELPER_SCRIPT_FOLDER="$(cd "$(dirname "$0")/.." && pwd)"
for script in "${HELPER_SCRIPT_FOLDER}/scripts/"*.sh; do . "${script}"; done
for script in "${HELPER_SCRIPT_FOLDER}/scripts/menu/"*.sh; do . "${script}"; done

get_script_version() { echo "test"; }

failures=0
DONE=0
# Une sortie prématurée (set -e) doit faire échouer le test.
trap '[ "$DONE" = 1 ] || { echo "ÉCHEC : sortie prématurée"; exit 1; }' EXIT
fail() {
  echo "ÉCHEC : $*"
  failures=$((failures + 1))
}

expect_model() {
  local got
  got="$(model_from_id "$1")"
  [ "$got" = "$2" ] || fail "model_from_id '$1' -> '$got', attendu '$2'"
}

expect_model "K1"        "K1"
expect_model "K1 Max"    "K1"
expect_model "k1c"       "K1"
expect_model "F001"      "3V3"
expect_model "F002"      "3V3"
expect_model "F005"      "3KE"
expect_model "F003"      "10SE"
expect_model "F004"      "E5M"
expect_model "inconnu"   ""

for model in K1 3V3 3KE 10SE E5M; do
  set_paths
  for catalog in install_catalog remove_catalog customize_catalog tools_catalog info_catalog; do
    menu_reset
    "$catalog"
    actions="$(printf '%s' "$MENU_ITEMS" | awk -F'|' '$1 == "I" { print $4 }')"
    for action in $actions; do
      type "$action" >/dev/null 2>&1 || fail "$model/$catalog : action '$action' introuvable"
    done
    missing="$(printf '%s' "$MENU_ITEMS" | awk -F'|' '$1 == "T" && $4 == "" { print $2 }')"
    [ -z "$missing" ] || fail "$model/$catalog : ligne d'état sans chemin : $missing"
    menu_draw "$catalog" >/dev/null || fail "$model/$catalog : affichage en erreur"
  done
  echo "OK $model"
done

[ "$failures" -eq 0 ] || { echo "$failures échec(s)"; exit 1; }
DONE=1
echo "Tous les tests de fumée sont passés."

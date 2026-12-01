#!/bin/sh
# Outil mainteneur, à lancer sur un PC (pas sur l'imprimante) depuis la racine du dépôt :
#   sh tools/update_versions.sh
#
# Récupère la dernière release de chaque composant, télécharge l'archive,
# calcule son SHA-256 et réécrit scripts/versions.sh avec des versions figées.
# Relire le diff, tester sur l'imprimante, puis committer.
#
# Prérequis : curl, sha256sum, sed. Variable optionnelle GITHUB_TOKEN pour
# éviter la limite de requêtes anonymes de l'API GitHub.

set -eu

VERSIONS_FILE="scripts/versions.sh"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

[ -f "$VERSIONS_FILE" ] || { echo "Lancer depuis la racine du dépôt." >&2; exit 1; }

api_get() {
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    curl -fsSL -H "Authorization: Bearer ${GITHUB_TOKEN}" "$1"
  else
    curl -fsSL "$1"
  fi
}

latest_tag() {
  api_get "https://api.github.com/repos/$1/releases/latest" \
    | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1
}

asset_sha256() {
  # $1 : dépôt  $2 : tag  $3 : asset
  curl -fsSL "https://github.com/$1/releases/download/$2/$3" -o "$WORK_DIR/$3"
  sha256sum "$WORK_DIR/$3" | awk '{print $1}'
}

set_var() {
  # Remplace NOM="..." dans le fichier des versions.
  sed -i "s|^$1=\".*\"|$1=\"$2\"|" "$VERSIONS_FILE"
  echo "  $1=$2"
}

pin() {
  # $1 : préfixe de variable  $2 : dépôt  $3 : asset
  tag="$(latest_tag "$2")"
  [ -n "$tag" ] || { echo "Impossible de lire la dernière release de $2" >&2; exit 1; }
  echo "$2 -> $tag"
  set_var "${1}_VERSION" "$tag"
  set_var "${1}_SHA256" "$(asset_sha256 "$2" "$tag" "$3")"
}

pin FLUIDD fluidd-core/fluidd fluidd.zip
pin MAINSAIL mainsail-crew/mainsail mainsail.zip
pin GUPPYFLO ballaswag/guppyflo guppyflo_mipsle.zip
pin GUPPY_SCREEN ballaswag/guppyscreen guppyscreen.tar.gz
set_var GUPPY_SCREEN_SMALL_SHA256 \
  "$(asset_sha256 ballaswag/guppyscreen "$(latest_tag ballaswag/guppyscreen)" guppyscreen-smallscreen.tar.gz)"

echo
echo "scripts/versions.sh mis à jour. Vérifier avec : git diff $VERSIONS_FILE"

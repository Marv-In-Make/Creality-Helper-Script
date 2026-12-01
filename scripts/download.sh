#!/bin/sh

# Téléchargements fiables : échec explicite sur erreur HTTP, fichier temporaire,
# contrôle SHA-256 quand il est connu (voir scripts/versions.sh).

set -e

# URL d'un asset de release GitHub.
#   $1 : dépôt (propriétaire/nom)  $2 : tag ou « latest »  $3 : nom de l'asset
function release_url() {
  if [ "$2" = "latest" ] || [ -z "$2" ]; then
    echo "https://github.com/$1/releases/latest/download/$3"
  else
    echo "https://github.com/$1/releases/download/$2/$3"
  fi
}

# Télécharge $1 vers $2 et vérifie le SHA-256 $3 s'il est fourni.
# Retourne 1 (et n'écrit pas $2) en cas d'échec.
function download_file() {
  local url="$1" dest="$2" expected="$3" actual
  local part="${dest}.part"
  rm -f "$part"
  if ! "$CURL" -fL --retry 3 --connect-timeout 20 "$url" -o "$part"; then
    rm -f "$part"
    error_msg "Download failed: $url"
    return 1
  fi
  if [ -n "$expected" ]; then
    if ! command -v sha256sum >/dev/null 2>&1; then
      rm -f "$part"
      error_msg "sha256sum is not available, cannot verify the download!"
      return 1
    fi
    actual="$(sha256sum "$part" | awk '{print $1}')"
    if [ "$actual" != "$expected" ]; then
      rm -f "$part"
      error_msg "Checksum mismatch for $(basename "$dest"), download rejected!"
      echo -e "   Expected: ${expected}"
      echo -e "   Got:      ${actual}"
      echo
      return 1
    fi
    echo -e "Info: Checksum verified."
  else
    echo -e "${yellow}Info: No pinned checksum for $(basename "$dest"), integrity not verified.${white}"
  fi
  mv "$part" "$dest"
}

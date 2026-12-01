#!/bin/sh

# Versions des composants téléchargés depuis GitHub.
#
# « latest » suit la dernière release publiée (comportement historique, non
# reproductible). Pour figer une version, renseigner le tag et le SHA-256 de
# l'archive : c'est ce que fait automatiquement tools/update_versions.sh,
# à lancer sur un PC avec accès Internet. Un SHA-256 vide désactive le contrôle
# d'intégrité pour ce composant (un avertissement est affiché).
#
# Fichier généré/maintenu par tools/update_versions.sh : garder le format
# NOM="valeur" sur une ligne par variable.

FLUIDD_VERSION="latest"
FLUIDD_SHA256=""

MAINSAIL_VERSION="latest"
MAINSAIL_SHA256=""

GUPPYFLO_VERSION="latest"
GUPPYFLO_SHA256=""

GUPPY_SCREEN_VERSION="latest"
GUPPY_SCREEN_SHA256=""
GUPPY_SCREEN_SMALL_SHA256=""

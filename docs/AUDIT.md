# Audit du Creality Helper Script

Date : 2026-12-01. Périmètre : 63 scripts shell (environ 9 000 lignes), 5 modèles d'imprimante.
Outils : ShellCheck 0.11.0 en dialecte BusyBox, relecture manuelle.

## 1. Synthèse

| Indicateur | Avant | Après étape 1 |
|---|---|---|
| Diagnostics ShellCheck (tous niveaux) | 657 | 0 au niveau warning (règles de style désactivées dans `.shellcheckrc`, voir section 4) |
| Erreurs de parsing ShellCheck | 1 (`git-backup.sh`) | 0 |
| Bugs fonctionnels avérés | 5 | 0 |
| CI | Aucune | ShellCheck + syntaxe BusyBox à chaque push |

## 2. Bugs corrigés dans l'étape 1

| # | Fichier | Problème | Impact | Correction |
|---|---|---|---|---|
| 1 | `scripts/kamp.sh` (installation) | `grep -q "[virtual_pins]"` est une classe de caractères : trouve presque toujours une ligne. La condition était en plus inversée. | `[virtual_pins]` ajouté à chaque réinstallation, même s'il existe déjà. Klipper fusionne les sections en double, donc pas de blocage au démarrage, mais `printer.cfg` accumule des lignes parasites (signalées par `helper diag`). | Regex ancrée `'^\[virtual_pins\]'`, logique remise dans le bon sens. |
| 2 | `scripts/kamp.sh` (suppression) | Même regex fausse ; le `sed` supprimait aussi les lignes commentées contenant `[virtual_pins]`. | Message trompeur, suppression trop large. | Regex ancrée dans le `grep` et le `sed`. |
| 3 | `files/git-backup/git-backup.sh` (option stop) | `[ -f mv /etc/init.d/S52Git-Backup ]` : test invalide, toujours en erreur. Le service était ensuite arrêté via un fichier qui n'existait plus. | L'arrêt définitif de Git Backup ne désactivait jamais le service : il redémarrait au boot. | Test corrigé, arrêt du service avant renommage. |
| 4 | `files/git-backup/git-backup.sh` (installation) | Le dossier surveillé était stocké dans la variable **`IFS`** (séparateur de mots du shell), puis écrit dans le `.env` sourcé par le service. | Découpage des mots cassé pour toute la suite du script et du service init.d (caractères `/ u s r d a t...` devenus séparateurs). | Variable renommée `CONFIG_DIR`. Le service `S52Git-Backup` utilise `CONFIG_DIR` avec repli sur le chemin par défaut, donc les anciennes installations continuent de fonctionner. |
| 5 | `scripts/usb_camera.sh` | Motif `1080p\|1080p` en double : la saisie `1080P` était refusée. | Gêne mineure. | Motif `1080p\|1080P`. |

Améliorations sûres incluses :

| Fichier | Changement |
|---|---|
| `helper.sh` | La mise à jour n'utilise plus `git reset --hard`. Les modifications locales sont mises de côté par `git stash` (avec le message pour les restaurer), puis `git pull --ff-only`. Si l'historique a divergé, rien n'est écrasé et l'erreur est affichée. |
| `scripts/menu/system_menu.sh` | Calculs RAM, disque, uptime réécrits en `$(...)` avec `awk` correctement cité (suppression des `cat \| grep \| awk {'...'}`). Résultat affiché identique. |

## 2 bis. Étape 2 : menu unique (fait)

| Avant | Après |
|---|---|
| 25 fichiers de menus (5 par modèle), environ 3 800 lignes | 3 fichiers : `engine.sh` (moteur), `catalog.sh` (contenu par modèle), `guards.sh` (prérequis), environ 880 lignes commentées |
| Navigation récursive : chaque retour au menu principal empilait un appel de fonction | Boucles : `b` revient au menu principal sans empiler |
| Détection du modèle et copie du service S58 exécutées au chargement du fichier | Fonctions `detect_model` et `install_factoryreset_service` appelées par `helper.sh` (testables) |
| Aucun test | `tests/menu_smoke.sh` vérifie les 5 modèles en CI |

Rendu vérifié : les 25 menus générés sont identiques caractère par caractère aux anciens, sauf les deux écarts volontaires ci-dessous.

Bugs supprimés par le refactor :

| Ancien fichier | Problème | Effet |
|---|---|---|
| `10SE/tools_menu_10SE.sh` | Appel à `tools_menu_ui_10see` (faute de frappe) après « Clear cache » | Le script s'arrêtait avec « not found » au lieu de réafficher le menu |
| `main_menu.sh` | Appel à `main_ui`, fonction inexistante | Code mort qui aurait planté |
| `3V3`, `3KE`, `10SE` remove | La suppression de Klipper Gcode Shell Command ne vérifiait pas Buzzer, Camera Settings et Useful Macros (pourtant disponibles sur 3V3) | Suppression possible d'un prérequis encore utilisé |
| `3V3` remove | La suppression de Moonraker ne vérifiait pas Guppy Screen | Guppy Screen cassé après suppression |
| `tools` | Message « alredy » | Corrigé en « already » |

Écarts volontaires :

| Modèle | Écart |
|---|---|
| E5M | Le menu Information n'affiche plus « Custom Boot Display », fonction non proposée sur ce modèle. |
| 3V3, 3KE, 10SE | Contrôles de dépendances complétés à la suppression (voir tableau ci-dessus). |

## 2 ter. Étape 3 : socle fiable (fait)

| Sujet | Avant | Après |
|---|---|---|
| Jeton GitHub (Git Backup) | En clair dans l'URL du remote (`.git/config` du dossier de config) et dans `.env` | Fichier `/usr/data/helper-script-backup/git-backup/.git-credentials` en `600`, utilisé via `git credential.helper store`. URL du remote sans jeton, `.env` sans jeton et en `600`. Les installations existantes sont migrées automatiquement au démarrage du service. |
| Modifications de config | Aucune sauvegarde avant les `sed -i` | Instantané de `printer.cfg`, `moonraker.conf`, `gcode_macro.cfg` avant chaque action Install / Remove / Customize / Tools concernée. 10 derniers gardés dans `/usr/data/helper-script-backup/config-snapshots`. Restauration depuis Backup & Restore (option 5), avec instantané de l'état courant avant restauration. |
| Téléchargements | `curl -L` sans `-f` : une page d'erreur 404 était enregistrée comme archive | `download_file` : échec HTTP détecté, fichier `.part` temporaire, contrôle SHA-256 si la version est figée, message clair et retour au menu en cas d'échec |
| Versions | `latest` / `nightly` en dur dans le code | Centralisées dans `scripts/versions.sh`. `tools/update_versions.sh` fige tag + SHA-256 depuis un PC |

Limite : les versions restent sur `latest` tant que `tools/update_versions.sh` n'a pas été lancé depuis une machine avec accès à GitHub (l'environnement de développement utilisé n'y avait pas accès). Les builds `nightly` de Guppy Screen ne sont, par nature, pas vérifiables.

## 2 quater. Étape 4 : outils (fait)

| Fonction | Détail |
|---|---|
| Diagnostic | `helper diag` ou Tools > Run diagnostic. Système, services, état Klipper via l'API Moonraker, contrôle de `printer.cfg` (includes introuvables = erreur, sections en double = avertissement), fonctions installées, instantanés, dernières erreurs de `klippy.log`. Rapport enregistré dans `printer_data/config/helper-diagnostic.txt`, téléchargeable depuis Fluidd / Mainsail. |
| Retour arrière automatique | Après chaque action qui modifie la config, `printer.cfg` est contrôlé. Si l'action a ajouté un include introuvable (Klipper ne démarrerait pas), le script propose de restaurer l'instantané pris juste avant (automatique en mode `-y`). |
| Mode ligne de commande | `helper list`, `status`, `install <id> [-y]`, `remove <id> [-y]`, `diag`, `snapshot`, `snapshots`, `restore <n>`, `version`, `help`. Les mêmes gardes et instantanés que les menus. `-y` répond oui aux confirmations ; les questions propres à certains modules (résolution caméra, build Guppy) restent interactives. |

## 3. Chantiers restants (priorisés)

### Priorité haute

| Constat | Où | Proposition |
|---|---|---|
| `set -e` dans chaque fichier sourcé, bascules `set +e`/`set -e` partout | Tous | Une seule politique d'erreur définie dans `helper.sh`, gestion explicite des codes retour. À faire avec un essai complet sur imprimante, car le changement touche tous les modules. |
| Éditions de `printer.cfg` par `sed -i` dispersées | Tous les modules | Fonctions communes `cfg_add_include` / `cfg_remove_include` idempotentes. Le filet de sécurité (instantanés) est en place, la factorisation peut se faire module par module. |
| Dépôts clonés sans version figée (Obico, OctoEverywhere, Mobileraker, OctoApp) | `paths.sh` | Ces projets fournissent leurs propres installeurs ; figer un commit seulement si un problème est constaté. |

### Priorité basse

| Constat | Où | Proposition |
|---|---|---|
| 35 Mo de binaires versionnés (`moonraker.tar.gz` 24 Mo, boot displays 10 Mo) | `files/` | Publier en assets de releases GitHub, télécharger avec checksum. |
| Chemin `/usr/data/helper-script` codé en dur | `main_menu.sh`, `git-backup.sh` | Utiliser `$HELPER_SCRIPT_FOLDER`. |
| Liens vers l'upstream abandonné (Wiki, changelog `tinyurl`, Ko-fi) | `README.md`, `helper.sh`, `.github/FUNDING.yml`, services | Pointer vers le fork MarvinMake. |
| `read` sans `-r`, mot-clé `function`, `local x=$(...)` | Partout | Nettoyage au fil du refactor (règles réactivées dans `.shellcheckrc` à la fin de l'étape 3). |
| `rm -rf /root/.cache` à chaque lancement | `helper.sh` | Ne vider que les caches connus du script. |

## 4. Règles ShellCheck désactivées (`.shellcheckrc`)

| Règle | Raison | Fin prévue |
|---|---|---|
| SC2154, SC2034, SC1090 | Variables globales partagées entre fichiers sourcés : faux positifs structurels. | Garder. |
| SC2112 (`function`) | Supporté par BusyBox, présent dans 236 fonctions. | Étape 2/3. |
| SC2162 (`read` sans `-r`) | 52 occurrences, sans impact sur des saisies y/n. | Étape 3. |
| SC2155 (`local x=$(...)`) | 2 occurrences, masque le code retour. | Étape 3. |

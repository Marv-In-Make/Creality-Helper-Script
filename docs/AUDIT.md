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
| 1 | `scripts/kamp.sh` (installation) | `grep -q "[virtual_pins]"` est une classe de caractères : trouve presque toujours une ligne. La condition était en plus inversée. | `[virtual_pins]` ajouté même s'il existe déjà : section dupliquée, Klipper refuse de démarrer après une réinstallation de KAMP. | Regex ancrée `'^\[virtual_pins\]'`, logique remise dans le bon sens. |
| 2 | `scripts/kamp.sh` (suppression) | Même regex fausse ; le `sed` supprimait aussi les lignes commentées contenant `[virtual_pins]`. | Message trompeur, suppression trop large. | Regex ancrée dans le `grep` et le `sed`. |
| 3 | `files/git-backup/git-backup.sh` (option stop) | `[ -f mv /etc/init.d/S52Git-Backup ]` : test invalide, toujours en erreur. Le service était ensuite arrêté via un fichier qui n'existait plus. | L'arrêt définitif de Git Backup ne désactivait jamais le service : il redémarrait au boot. | Test corrigé, arrêt du service avant renommage. |
| 4 | `files/git-backup/git-backup.sh` (installation) | Le dossier surveillé était stocké dans la variable **`IFS`** (séparateur de mots du shell), puis écrit dans le `.env` sourcé par le service. | Découpage des mots cassé pour toute la suite du script et du service init.d (caractères `/ u s r d a t...` devenus séparateurs). | Variable renommée `CONFIG_DIR`. Le service `S52Git-Backup` utilise `CONFIG_DIR` avec repli sur le chemin par défaut, donc les anciennes installations continuent de fonctionner. |
| 5 | `scripts/usb_camera.sh` | Motif `1080p\|1080p` en double : la saisie `1080P` était refusée. | Gêne mineure. | Motif `1080p\|1080P`. |

Améliorations sûres incluses :

| Fichier | Changement |
|---|---|
| `helper.sh` | La mise à jour n'utilise plus `git reset --hard`. Les modifications locales sont mises de côté par `git stash` (avec le message pour les restaurer), puis `git pull --ff-only`. Si l'historique a divergé, rien n'est écrasé et l'erreur est affichée. |
| `scripts/menu/system_menu.sh` | Calculs RAM, disque, uptime réécrits en `$(...)` avec `awk` correctement cité (suppression des `cat \| grep \| awk {'...'}`). Résultat affiché identique. |

## 3. Chantiers restants (priorisés)

### Priorité haute (étape 3)

| Constat | Où | Risque | Proposition |
|---|---|---|---|
| Jeton GitHub en clair dans l'URL du remote et dans `.env` | `git-backup.sh` | Fuite du jeton (lisible dans `.git/config` du dossier config, visible depuis Fluidd/Mainsail). | Stocker le jeton dans un fichier `chmod 600` hors du dossier config et passer par `git credential` ou `GIT_ASKPASS`. |
| Téléchargements `latest` / `nightly` sans version ni checksum | `paths.sh` (Fluidd, Mainsail, Guppy Screen, GuppyFlo) | Une release cassée en amont casse l'installation ; pas de contrôle d'intégrité. | Versions figées + SHA-256 dans un fichier `versions.env`, fonction commune `download_verified`. |
| Éditions de `printer.cfg` par `sed -i` sans sauvegarde | Tous les modules | Une erreur laisse l'imprimante sans configuration valide. | Fonctions communes `cfg_add_include`, `cfg_remove_include`, `cfg_has_section` avec copie horodatée avant écriture. |
| `set -e` dans chaque fichier sourcé, bascules `set +e`/`set -e` partout | Tous | Arrêts imprévisibles en plein milieu d'une modification de cfg. | Une seule politique d'erreur définie dans `helper.sh`, gestion explicite des codes retour dans les fonctions communes. |

### Priorité moyenne (étape 2)

| Constat | Où | Proposition |
|---|---|---|
| Menus dupliqués pour 5 modèles (environ 2 400 lignes) | `scripts/menu/<MODELE>/` | Moteur de menu unique + fichier de capacités par modèle (`models/K1.conf` : liste des modules disponibles). |
| Détection du modèle et titres en cascade de `if` | `main_menu.sh` | Table `code -> modèle -> libellé` unique. |
| Variantes de fichiers par modèle choisies par `if [ "$model" = "K1" ]` dispersés | `kamp.sh`, `usb_camera.sh`, `m600_support.sh`... | Variables de variante résolues une fois dans `set_paths` selon `$model`. |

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

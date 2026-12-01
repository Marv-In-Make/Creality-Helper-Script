# AGENTS.md

Guide opérationnel pour tout agent (Claude Code, Codex, Cursor, etc.) qui reprend ce dépôt. À lire avant de modifier quoi que ce soit.

## 1. Le projet en bref

Creality Helper Script est un installeur interactif en shell qui ajoute des fonctions (Moonraker, Fluidd, Mainsail, KAMP, Guppy Screen, macros, sauvegardes...) aux imprimantes Creality sous Klipper.

| Élément | Valeur |
|---|---|
| Mainteneur | MarvinMake (GitHub `Marv-In-Make`) |
| Statut | Fork indépendant. L'upstream (Guilouz) est abandonné : aucune contrainte de compatibilité de merge avec lui. |
| Imprimante de test du mainteneur | Creality **K1 Max** (`model="K1"` dans le script) |
| Langue des échanges avec le mainteneur | Français |
| Wiki | Dépôt séparé `Marv-In-Make/Creality-Helper-Script-Wiki` (MkDocs) |

## 2. Environnement d'exécution cible

Le script tourne **sur l'imprimante**, pas sur un PC. Toute modification doit respecter ces contraintes :

| Contrainte | Conséquence |
|---|---|
| Shell = **BusyBox ash** (`/bin/sh`) | Pas de bash. `[[ ]]`, `function`, `local`, `echo -e` sont tolérés par BusyBox mais pas les tableaux, `$'...'`, `<<<`, `mapfile`, `${var,,}`. |
| CPU MIPS (mipsel), RAM limitée | Pas de dépendance lourde. Pas de Python 3 récent garanti (Python 3.8 sur K1). |
| Exécution en **root** | Chaque `rm -rf` ou `sed -i` touche directement le système de l'imprimante. |
| Outils disponibles | BusyBox (sed, awk, grep, wget), `git`, un `curl` embarqué (`files/fixes/curl`), `opkg` uniquement si Entware est installé. |
| Chemin d'installation | `/usr/data/helper-script` (codé en dur à quelques endroits, voir `docs/AUDIT.md`). |
| Données utilisateur | `/usr/data/printer_data/config/` (printer.cfg, moonraker.conf, gcode_macro.cfg). |

## 3. Architecture

```
helper.sh                 Point d'entrée : source tous les scripts, détecte le modèle, gère la mise à jour, lance main_menu
scripts/paths.sh          set_paths() : couleurs + TOUTES les variables de chemins ; set_permissions()
scripts/versions.sh       Versions figées et SHA-256 des composants téléchargés (généré par tools/update_versions.sh)
scripts/download.sh       release_url, download_file (échec HTTP explicite + contrôle SHA-256)
scripts/config_snapshot.sh Instantanés automatiques de printer.cfg / moonraker.conf / gcode_macro.cfg et restauration
scripts/diagnostic.sh     cfg_errors / cfg_warnings (contrôle de printer.cfg) et run_diagnostic (rapport)
scripts/cli.sh            Mode ligne de commande : helper list|status|install|remove|diag|snapshot|snapshots|restore
scripts/<module>.sh       Un fichier par fonctionnalité : <module>_message, install_<module>, remove_<module>
scripts/menu/functions.sh Dessin des cadres (top_line, title, menu_option...), messages (ok_msg, error_msg),
                          prompts (install_msg, remove_msg), wrappers start/stop des services
scripts/menu/engine.sh    Moteur de menu générique : is_model, menu_item/menu_section/menu_status, menu_loop
scripts/menu/catalog.sh   Contenu des menus Install, Remove, Customize, Tools, Information, filtré par modèle
scripts/menu/guards.sh    Gardes can_<action> : prérequis et messages d'erreur avant chaque action
scripts/menu/main_menu.sh Détection du modèle (detect_model, model_from_id) et menu principal
tests/menu_smoke.sh       Test de fumée des menus pour les 5 modèles (sans imprimante)
tools/update_versions.sh  Outil mainteneur (sur PC) : fige les versions et calcule les SHA-256
files/                    Fichiers déployés sur l'imprimante (cfg Klipper, services init.d, binaires, archives)
```

Modèles supportés et code `$model` :

| Code | Imprimantes | Détection (`get_sn_mac.sh model`) |
|---|---|---|
| `K1` | K1, K1C, K1 Max | contient `K1` |
| `3V3` | Ender-3 V3, Ender-3 V3 Plus | `F001`, `F002` |
| `3KE` | Ender-3 V3 KE | `F005` |
| `10SE` | CR-10 SE | `F003` |
| `E5M` | Ender-5 MAX | `F004` |

Points à connaître :

1. Tous les fichiers sont **sourcés** dans le même shell : variables et fonctions sont globales. Les variables de `paths.sh` ne sont disponibles qu'après `set_paths`.
2. Fonctionnement d'un menu : `menu_loop 'TITRE' <catalogue>` appelle la fonction catalogue (qui remplit `MENU_ITEMS` via `menu_item verbe libellé action`), numérote les entrées, puis, sur un choix, appelle `can_<action>` s'il existe et, si le garde retourne 0, `perform_action <action>` (instantané, action, contrôle de `printer.cfg`, proposition de retour arrière). Le mode ligne de commande (`scripts/cli.sh`) passe exactement par les mêmes gardes et `perform_action`. Ne jamais appeler une action dans un `if` ou derrière `||` : `set -e` y est désactivé et une installation qui échoue continuerait. `b` retourne au menu principal (boucle, pas de récursion), `q` quitte.
3. Un garde `can_<action>` affiche la raison du refus avec `error_msg` et retourne 1. Les helpers `require_absent`, `require_present`, `require_no_dependents`, `require_moonraker_nginx`, `require_webui`, `require_entware`, `require_shell_command` couvrent la plupart des cas et adaptent les messages au modèle.
4. `is_model K1 E5M` teste le modèle courant. Un modèle non reconnu se comporte comme `10SE`.
5. Les fonctions de service (`stop_klipper`, `restart_moonraker`...) basculent `set +e` / `set -e` autour des appels init.d.

## 4. Conventions de code

1. Shebang `#!/bin/sh`. Code compatible BusyBox ash (vérifié en CI).
2. Toujours citer les variables : `"$PRINTER_CFG"`, `"$HS_CONFIG_FOLDER"/KAMP`.
3. Nouveau chemin = nouvelle variable dans `set_paths()` de `scripts/paths.sh`, jamais de chemin en dur dans un module.
4. Détection d'une section Klipper dans un cfg : regex ancrée et crochets échappés, par exemple `grep -q '^\[virtual_pins\]' "$PRINTER_CFG"`. Ne jamais écrire `grep "[section]"` (classe de caractères, c'est le bug corrigé dans `kamp.sh`).
5. Toute modification de `printer.cfg`, `moonraker.conf` ou `gcode_macro.cfg` doit être **idempotente** : vérifier avant d'ajouter, ne jamais dupliquer une section (Klipper les fusionne, mais le fichier se pollue et devient illisible). Un include vers un fichier absent empêche en revanche Klipper de démarrer : c'est ce que détecte `cfg_errors`.
6. Chaque `install_<module>` a son `remove_<module>` qui annule exactement ses modifications.
7. Ne jamais nommer une variable `IFS`, `PATH`, `HOME` ou autre variable spéciale du shell.
8. Messages affichés à l'utilisateur en anglais (cohérence avec l'existant). Commentaires de code et documentation interne en français.
9. Aucun secret en dur. Les jetons saisis par l'utilisateur (git-backup) ne doivent jamais être commités, journalisés, ni placés dans une URL : ils vont dans un fichier `chmod 600` hors du dossier de config (voir `store_credentials` dans `files/git-backup/git-backup.sh`).
10. Tout téléchargement passe par `download_file url destination sha256` et ses variables de version dans `scripts/versions.sh`. Jamais de `"$CURL" -L` direct. En cas d'échec, afficher l'erreur et `return 0` (un `return 1` arrête tout le script à cause de `set -e`).
11. Les actions de menu dont le nom commence par `install_`, `remove_`, `restore_`, `prevent_`, `allow_`, `enable_`, `disable_` déclenchent un instantané automatique de la configuration (`action_needs_snapshot`). Une nouvelle action qui modifie la config sans suivre ce nommage doit être ajoutée à `action_needs_snapshot`.

## 5. Ajouter une fonctionnalité ou un modèle

Nouvelle fonctionnalité :

1. Créer `scripts/<module>.sh` avec `<module>_message`, `install_<module>`, `remove_<module>` sur le modèle de `scripts/kamp.sh`.
2. Déclarer les chemins dans `set_paths()`.
3. Déposer les fichiers dans `files/<module>/`.
4. Ajouter une ligne dans `modules_catalog` (`scripts/menu/catalog.sh`), précédée de `is_model ... &&` si elle ne concerne que certains modèles. Elle apparaît alors dans les menus Install et Remove.
5. Ajouter la ligne d'état correspondante dans `info_catalog`.
6. Écrire `can_install_<module>` et `can_remove_<module>` dans `scripts/menu/guards.sh` (déjà installé, prérequis, dépendants). Si un autre module dépend du nouveau, compléter son `require_no_dependents`.
7. Lancer les vérifications de la section 6 et documenter la fonction dans le Wiki.

Nouveau modèle :

1. Ajouter son identifiant dans `model_from_id` (`scripts/menu/main_menu.sh`) et son libellé dans `script_title`.
2. Ajouter le code modèle dans les listes `is_model` de `catalog.sh` pour chaque fonctionnalité compatible.
3. Ajouter le code dans la boucle et dans les `expect_model` de `tests/menu_smoke.sh`.

## 6. Vérifier

Commandes à lancer depuis la racine avant chaque commit (identiques à la CI `.github/workflows/lint.yml`) :

```sh
# ShellCheck 0.10+ (pip install shellcheck-py si absent). Config dans .shellcheckrc
find . -name '*.sh' -not -path './.git/*' | xargs shellcheck -S warning

# Syntaxe BusyBox (apt install busybox si absent)
for f in $(find . -name '*.sh' -not -path './.git/*'); do busybox sh -n "$f" || echo "KO $f"; done

# Test de fumée des menus (5 modèles, aucune action exécutée)
busybox sh tests/menu_smoke.sh

# Fonctions communes : téléchargement, instantanés (nécessite curl)
busybox sh tests/lib_smoke.sh
```

La CI doit être verte. Aucun test automatisé ne remplace un essai sur la machine : toute modification qui touche un fichier de configuration Klipper ou un service init.d doit être signalée au mainteneur comme « à tester sur K1 Max » dans la description de la PR.

## 7. Règles de sécurité pour un agent

1. Ne jamais exécuter `helper.sh` ni un script de `scripts/` sur la machine de développement : ils écrivent dans `/usr`, `/etc/init.d` et `/root` en root.
2. Ne jamais se connecter en SSH à l'imprimante sans demande explicite du mainteneur.
3. Ne jamais pousser sur `main` : travailler sur une branche et ouvrir une PR en brouillon.
4. Ne pas supprimer ni remplacer les binaires de `files/` (curl, nginx, moonraker.tar.gz...) sans plan validé : ils sont compilés pour MIPS et non reproductibles facilement.
5. Une PR = un sujet. Les corrections de bug et les refactors vont dans des PR séparées.

## 8. Feuille de route

| Étape | Contenu | État |
|---|---|---|
| 1 | Audit ShellCheck, CI, correction des bugs avérés, AGENTS.md | Fait, à valider sur K1 Max |
| 2 | Moteur de menu unique piloté par une table de capacités par modèle | Fait, à valider sur K1 Max |
| 3 | Jeton Git Backup protégé, instantanés automatiques de config, téléchargements versionnés avec checksum | Fait, à valider sur K1 Max. Reste : figer les versions (`tools/update_versions.sh`), politique `set -e` |
| 4 | Mode ligne de commande, retour arrière automatique, diagnostic, mise à jour du Wiki | Fait, à valider sur K1 Max |

Le détail des constats et des chantiers restants est tenu à jour dans `docs/AUDIT.md`. Mettre ce tableau et l'audit à jour à la fin de chaque étape.

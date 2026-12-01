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
helper.sh                 Point d'entrée : source tous les scripts, gère la mise à jour, lance main_menu
scripts/paths.sh          set_paths() : couleurs + TOUTES les variables de chemins ; set_permissions()
scripts/<module>.sh       Un fichier par fonctionnalité : <module>_message, install_<module>, remove_<module>
scripts/menu/functions.sh Dessin des menus (top_line, title, menu_option...), messages (ok_msg, error_msg),
                          prompts (install_msg, remove_msg), wrappers start/stop des services
scripts/menu/main_menu.sh Détection du modèle ($model) puis menu principal
scripts/menu/<MODELE>/    install_menu_*, remove_menu_*, customize_menu_*, tools_menu_*, info_menu_*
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
2. Les menus par modèle sont des copies quasi identiques (environ 2 400 lignes dupliquées). C'est l'objet de l'étape 2 de la feuille de route : ne pas ajouter de nouvelle duplication, factoriser si possible.
3. Les fonctions de service (`stop_klipper`, `restart_moonraker`...) basculent `set +e` / `set -e` autour des appels init.d.
4. `run "fonction" "menu_a_reafficher"` (dans `functions.sh`) exécute une action puis réaffiche le menu.

## 4. Conventions de code

1. Shebang `#!/bin/sh`. Code compatible BusyBox ash (vérifié en CI).
2. Toujours citer les variables : `"$PRINTER_CFG"`, `"$HS_CONFIG_FOLDER"/KAMP`.
3. Nouveau chemin = nouvelle variable dans `set_paths()` de `scripts/paths.sh`, jamais de chemin en dur dans un module.
4. Détection d'une section Klipper dans un cfg : regex ancrée et crochets échappés, par exemple `grep -q '^\[virtual_pins\]' "$PRINTER_CFG"`. Ne jamais écrire `grep "[section]"` (classe de caractères, c'est le bug corrigé dans `kamp.sh`).
5. Toute modification de `printer.cfg`, `moonraker.conf` ou `gcode_macro.cfg` doit être **idempotente** : vérifier avant d'ajouter, ne jamais dupliquer une section (Klipper refuse de démarrer).
6. Chaque `install_<module>` a son `remove_<module>` qui annule exactement ses modifications.
7. Ne jamais nommer une variable `IFS`, `PATH`, `HOME` ou autre variable spéciale du shell.
8. Messages affichés à l'utilisateur en anglais (cohérence avec l'existant). Commentaires de code et documentation interne en français.
9. Aucun secret en dur. Les jetons saisis par l'utilisateur (git-backup) ne doivent jamais être commités ni journalisés.

## 5. Ajouter une fonctionnalité

1. Créer `scripts/<module>.sh` avec `<module>_message`, `install_<module>`, `remove_<module>` sur le modèle de `scripts/kamp.sh`.
2. Déclarer les chemins dans `set_paths()`.
3. Déposer les fichiers dans `files/<module>/`.
4. Ajouter l'entrée dans les menus `install_menu_*` et `remove_menu_*` de chaque modèle concerné, ainsi que la ligne d'état dans `info_menu_*`.
5. Documenter la fonction dans le Wiki.

## 6. Vérifier

Commandes à lancer depuis la racine avant chaque commit (identiques à la CI `.github/workflows/lint.yml`) :

```sh
# ShellCheck 0.10+ (pip install shellcheck-py si absent). Config dans .shellcheckrc
find . -name '*.sh' -not -path './.git/*' | xargs shellcheck -S warning

# Syntaxe BusyBox (apt install busybox si absent)
for f in $(find . -name '*.sh' -not -path './.git/*'); do busybox sh -n "$f" || echo "KO $f"; done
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
| 1 | Audit ShellCheck, CI, correction des bugs avérés, AGENTS.md | En cours (voir `docs/AUDIT.md`) |
| 2 | Moteur de menu unique piloté par une table de capacités par modèle | À faire |
| 3 | Bibliothèque commune : édition idempotente des cfg avec sauvegarde, téléchargements versionnés avec checksum, journalisation | À faire |
| 4 | Mode non interactif (`helper install kamp`), rollback, diagnostic, mise à jour du Wiki | À faire |

Le détail des constats et des chantiers restants est tenu à jour dans `docs/AUDIT.md`. Mettre ce tableau et l'audit à jour à la fin de chaque étape.

# Creality Helper Script

## About

This script intended for use on Creality **K1 Series**, **Ender-3 V3 Series**, **Ender-5 MAX** and **CR-10 SE** printers allows to add more features.

Independent fork maintained by MarvinMake, based on the original work of Cyril Guislain (Guilouz), which is no longer maintained.

If you don't know what you're doing, I don't recommend following this guide.

## Installation

Connect to your printer with SSH, then:

```sh
git clone --depth 1 https://github.com/Marv-In-Make/Creality-Helper-Script.git /usr/data/helper-script
sh /usr/data/helper-script/helper.sh
```

Already installed from the original repository? Point it to this fork:

```sh
git -C /usr/data/helper-script remote set-url origin https://github.com/Marv-In-Make/Creality-Helper-Script.git
```

## Command line

Without argument, `helper` opens the interactive menu. Commands are also available:

| Command | Description |
|---|---|
| `helper list` | Features available for this printer |
| `helper status` | Installed features |
| `helper install <id> [-y]` | Install a feature (`-y` answers yes to confirmations) |
| `helper remove <id> [-y]` | Remove a feature |
| `helper diag` | Diagnostic report, saved in the config folder |
| `helper snapshot` / `helper snapshots` / `helper restore <n>` | Configuration snapshots |

A snapshot of `printer.cfg`, `moonraker.conf` and `gcode_macro.cfg` is taken automatically before every action that changes the configuration. If an action leaves `printer.cfg` referencing a missing file, the script offers to restore it.

## Wiki

Guide to use it is available here: [Wiki](https://guilouz.github.io/Creality-Helper-Script-Wiki/)

## Contributing

See [AGENTS.md](AGENTS.md) for architecture, conventions and checks, and [docs/AUDIT.md](docs/AUDIT.md) for the current state of the refactor.

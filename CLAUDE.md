# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Single-user NixOS flake (nixos-26.05 + home-manager release-26.05) for two hosts, `desktop` and `laptop`. It is a Hyprland desktop: a Quickshell (QML) shell, a Lua Hyprland config, and a custom dark/light theme manager.

## Commands

```sh
nix fmt                               # nixfmt-tree (skips hosts/*/hardware-configuration.nix)
nix flake check                       # checks: format, deadnix, qml (qmllint)
nix build .#checks.x86_64-linux.qml   # run a single check (format | deadnix | qml)
nix build .#build-desktop             # full system build; also shellchecks every writeShellApplication script
nix build .#verify-hyprland-desktop   # Hyprland --verify-config on the generated Lua config
nix run .#qs-test-desktop -- verify   # load the shell headless, call every IPC target, test Settings
nix run .#qs-test-desktop -- shoot DIR && nix run .#qs-test-desktop -- compare OLD DIR   # pixel regression
# replace "desktop" with "laptop" for the other host
nixos-rebuild switch --sudo --flake /etc/nixos   # apply (zsh alias: rebuild)
```

- New files must be `git add`ed before Nix will see them, because flakes only copy tracked files.
- The `qml` check fails only on QML syntax errors; a clean build doesn't prove the shell loads. `qs-test` does: it runs the built config in an isolated headless sway (own HOME/XDG dirs and session bus, no system bus, theme-core and the settings file redirected), so it never touches the live session. A refactor should `compare` pixel-identical to a shoot taken before it; masks cover clocks, live metrics and the cursor. It can't see workspaces (no Hyprland) or real devices.

## Layout and wiring

- `flake.nix`: `mkHost` builds `hosts/<name>` + `modules/` (NixOS) and puts `home/` in as the home-manager user `config.my.user`. `inputs` goes to both levels as a special arg. `pkgs.unstable.*` comes from an overlay in `modules/nix.nix`.
- `modules/options.nix` defines `my.*` (user, monitors, apps, font, location, fileIndex, notifications, recording, grub). This is the single source for personal values. Defaults live there, and hosts set only what differs between machines. Home-manager modules read these values through `osConfig.my`.
- Home-manager has its own `my.theme.*` options (`home/theme/default.nix`) and `my.shell.*` (`home/quickshell/settings.nix`). Hosts set them with `home-manager.users.${config.my.user}.my.theme...` (example: the laptop's `defaultMode = "light"`).

### Quickshell (`home/quickshell/`, architecture and decisions in its README.md, written in Portuguese)
- `config/` is copied into a store path. Top-level dirs are `qs.<dir>` modules with a one-way dependency rule: `modules/<feature>` (views) → `services/` (one singleton per system domain, shared by all screens) / `core/` (`Popups`, `Screens`, `Windows`, `Ipc.qml`) / `config/` / `style/` (`Theme` palette, `Tokens` sizes/motion, `Icons` glyphs) / `components/`.
- Nix generates `config/Host.qml` (structural values: font, apps, palettes, file paths) and `config/Schema.qml` (from `my.shell.settings`), and links every script and every program the QML runs into `scripts/`. QML runs them with `Quickshell.shellPath("scripts/<name>")`, never from PATH. New script: `scripts/<name>.sh` plus an entry in `default.nix` with its `runtimeInputs`. A rebuild restarts the `quickshell` user service through `X-Restart-Triggers`.
- Runtime preferences: a key is overridable only if declared in `my.shell.settings` (type, default, range, group, label); the settings app (`modules/settings`) is generated from that schema. `config/Settings.qml` is the only writer of `~/.config/quickshell-desktop/settings.json` (not HM-managed); consumers read `Settings.values["key"]`. Structural values (monitors, fonts, apps, palettes) stay Nix-only.
- Visual tokens: no color, glyph or shared size literals outside `style/`; a component-specific size is a named property at the top of its file. Corners are square.
- IPC (`core/Ipc.qml`): `appLauncher`, `controlCenter`, `calendar`, `shell`, `notifications`, `theme`, `recording`, `lock`, `settings`. Hyprland binds, hypridle's `lock_cmd`, `record.sh` and `qs-test` call it with `qs ipc call <target> <fn>`.

### Hyprland
- Uses `configType = "lua"` (the `hl.*` API). `home/hyprland/config/conf/*.lua` is linked verbatim. Nix generates `conf/monitors.lua` from `my.monitors`, and `conf/generated.lua` (apps, keyboard layout, cursor size, script store paths), which the Lua reads with `require("conf.generated")`.
- Hyprland keeps every keybind (so they work with the shell down and on the lock screen), window rules, monitors and the session; UI lives in Quickshell.

### Theme manager (`home/theme/`, full contract in `home/theme/README.md`, written in Portuguese)
- `themes/{dark,light}.json` are the only source of colors. `themes/<app>.nix` maps a palette to app-specific values.
- `theme-core` owns the state file `~/.local/state/theme-manager/current` and runs each registered adapter (`adapters/<app>/`) with a timeout. Exit codes: 0 applied, 10 unchanged, 11 pending, 12 skipped, anything else failed. Adapters must be idempotent. `themectl dark|light|toggle|status` is the CLI.
- On every HM activation, `theme-core apply` re-runs the adapters. A module that regenerates a file an adapter edits must activate before it (`lib.hm.dag.entryBefore [ "themeManager" ]`, as `home/vscode` does for `settings.json`. An assertion keeps the theme keys out of `home/vscode/settings.nix`).
- Quickshell's `Theme.qml` watches the state file and changes only by calling theme-core. hyprlock has no adapter: a wrapper picks a per-mode config when it starts.

### Lock screen and login
- Quickshell draws the lock screen (`modules/lock`, PAM service `quickshell`). hypridle's `lock_cmd` (`lock-session` in `home/hyprland/default.nix`) waits for the compositor to confirm the lock (`lock isLocked`) and falls back to `hyprlock` otherwise.
- SDDM runs under weston with a custom theme (`modules/sddm-theme`) that mimics hyprlock. `modules/desktop.nix` gives weston and the kernel console the same per-monitor modes as Hyprland, so no modeset happens between boot, login, and session.
- GRUB replaces systemd-boot. The theme is generated by `modules/grub/build.sh`, which can be run by hand to preview it: `./build.sh HEIGHT OUT`.

## Conventions

- Comments explain *why* (hardware quirks, ordering constraints) and are written in English. The theme and Quickshell READMEs are the exception (Portuguese).
- QML: don't name properties `on<Uppercase>` (e.g. `onAccent`). QML parses them as signal handlers and the binding never updates.
- `templates/` holds standalone dev-shell flakes (`nix flake init -t /etc/nixos#rust|c|esp32`). They are not part of the system build.

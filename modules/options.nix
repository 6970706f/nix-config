{ config, lib, ... }:

let
  inherit (lib) mkOption types;

  monitor = types.submodule {
    options = {
      output = mkOption {
        type = types.str;
        example = "DP-3";
      };
      width = mkOption { type = types.ints.positive; };
      height = mkOption { type = types.ints.positive; };
      refresh = mkOption {
        type = types.ints.positive;
        default = 60;
      };
      scale = mkOption {
        type = types.number;
        default = 1;
      };
    };
  };
in
{
  # Everything personal lives here as a default; hosts only set what differs per machine.
  options.my = {
    user = mkOption {
      type = types.str;
      default = "user";
      description = "Login name of the single user this config is built for.";
    };

    monitors = mkOption {
      type = types.nonEmptyListOf monitor;
      description = "Displays for Hyprland; the first one is also the default for my.grub.mode.";
    };

    # the one place app commands are written; Hyprland gets them through conf/generated.lua,
    # quickshell through Host.qml. Installing them is still home/packages.nix's job.
    apps = {
      terminal = mkOption {
        type = types.str;
        default = "kitty";
        description = ''
          Terminal command; also the window class Hyprland floats. Hyprland and the
          launcher pass it kitty's `-e`/`--hold` flags.
        '';
      };

      terminalEditor = mkOption {
        type = types.str;
        default = "vim";
        description = "Editor for terminal programs (git, sudoedit, ...), exported as EDITOR.";
      };

      editor = mkOption {
        type = types.str;
        default = "code";
        description = "Graphical editor command (VS Code's executable is `code`), opened by SUPER+C and the launcher.";
      };

      browser = mkOption {
        type = types.str;
        default = "librewolf";
        description = "Browser command; its <name>.desktop entry becomes the default for web links.";
      };

      fileManager = mkOption {
        type = types.str;
        default = "thunar";
        description = "File manager command; also the window class Hyprland floats.";
      };
    };

    font = mkOption {
      type = types.str;
      default = "JetBrainsMono Nerd Font";
      description = "Font family used, at ExtraLight, by kitty, hyprlock, sddm and quickshell.";
    };

    # location, fileIndex depth/entries, notifications and recording.encoder are the defaults of
    # the shell's runtime settings (home/quickshell/settings.nix): the settings app can override
    # them without a rebuild
    location = {
      name = mkOption {
        type = types.str;
        default = "Medianeira, PR";
      };
      latitude = mkOption {
        type = types.number;
        default = -25.2953;
      };
      longitude = mkOption {
        type = types.number;
        default = -54.0939;
      };
    };

    fileIndex = {
      maxDepth = mkOption {
        type = types.ints.positive;
        default = 4;
        description = "How deep the launcher's file search descends into each searched directory.";
      };
      maxEntries = mkOption {
        type = types.ints.positive;
        default = 120;
        description = "Entries kept per searched directory, in find order (not by relevance).";
      };
      entriesPerDirectory = mkOption {
        type = types.attrsOf types.ints.positive;
        default = { };
        example = {
          "/etc/nixos" = 400;
        };
        description = "maxEntries overrides for specific searched directories (absolute paths).";
      };
    };

    notifications = {
      persistHistory = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Keep the notification history (app, summary and body) on disk across quickshell
          restarts. Off: history lives only in memory and any saved copy is wiped at startup.
        '';
      };
      retentionDays = mkOption {
        type = types.ints.unsigned;
        default = 7;
        description = "When persisting, drop saved notifications older than this (0 keeps them forever).";
      };
    };

    recording = {
      encoder = mkOption {
        type = types.str;
        default = "h264_vaapi";
        description = ''
          wf-recorder codec. A *_vaapi codec is only used after vainfo confirms the
          render node can encode it; otherwise, or if wf-recorder dies on start with
          it, the recorder falls back to libx264.
        '';
      };
      device = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/dev/dri/by-path/pci-0000:03:00.0-render";
        description = ''
          DRM render node for VA-API (symlinks are resolved). null leaves the choice to
          wf-recorder, which uses the GPU the compositor renders on.
        '';
      };
    };

    grub.mode = mkOption {
      type = types.strMatching "[0-9]+x[0-9]+";
      default =
        let
          primary = builtins.head config.my.monitors;
        in
        "${toString primary.width}x${toString primary.height}";
      defaultText = lib.literalMD "the size of the first entry in `my.monitors`";
      description = ''
        Video mode GRUB asks the firmware for (with "auto" as fallback). Firmware may not
        offer the same modes Hyprland uses: check `videoinfo` in the GRUB console and set
        a mode it lists.
      '';
    };

    grub.themeHeight = mkOption {
      type = types.ints.positive;
      default = lib.toInt (lib.last (lib.splitString "x" config.my.grub.mode));
      defaultText = lib.literalMD "the height in `my.grub.mode`";
      description = "Screen height the GRUB theme is laid out for.";
    };

    grub.removableEfi = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Install GRUB at the fallback path \EFI\BOOT\BOOTX64.EFI without touching NVRAM,
        for firmware that ignores or reorders its boot entries.
      '';
    };
  };
}

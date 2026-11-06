{ lib, ... }:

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
      description = "Displays for Hyprland; the first one also sizes the GRUB theme.";
    };

    terminal = mkOption {
      type = types.str;
      default = "kitty";
      description = "Terminal command; also the window class Hyprland floats.";
    };

    browser = mkOption {
      type = types.str;
      default = "librewolf";
      description = "Browser command; its <name>.desktop entry becomes the default for web links.";
    };

    font = mkOption {
      type = types.str;
      default = "JetBrainsMono Nerd Font";
      description = "Font family used, at ExtraLight, by kitty, hyprlock, sddm and quickshell.";
    };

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

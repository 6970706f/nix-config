{ pkgs, ... }:

{
  # The NixOS module provides Hyprland and its portal, so Home Manager only writes the config.
  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";

    extraConfig = ''
      require("conf.monitors")
      require("conf.environment")
      require("conf.autostart")
      require("conf.appearance")
      require("conf.input")
      require("conf.keybinds")
      require("conf.windowrules")
    '';
  };

  # Used by the media keybindings.
  home.packages = [ pkgs.playerctl ];

  # No settings: the service reads the hypridle.conf linked below.
  services.hypridle.enable = true;

  # hyprlock runs in this service's cgroup; killing it on a restart would leave the
  # session locked with no client to unlock it.
  systemd.user.services.hypridle.Service.KillMode = "process";

  services.awww.enable = true;

  # Shows the authentication prompt for pkexec, internal disks and system flatpaks.
  services.hyprpolkitagent.enable = true;

  services.cliphist = {
    enable = true;
    # This single watcher already stores images when nothing offers text; the extra
    # image watcher would add a second entry for copies that offer both.
    allowImages = false;
    # Keeps cliphist's own limits; the module's defaults would trim the history to 500.
    extraOptions = [ ];
  };

  # Recursive keeps ~/.config/hypr a real directory, which Home Manager also writes into.
  # Scripts keep the executable bit they have in git.
  xdg.configFile = {
    "hypr/conf" = {
      source = ./config/conf;
      recursive = true;
    };
    "hypr/media" = {
      source = ./config/media;
      recursive = true;
    };
    "hypr/scripts" = {
      source = ./config/scripts;
      recursive = true;
    };

    "hypr/hyprlock.conf".source = ./config/hyprlock.conf;
    "hypr/hypridle.conf".source = ./config/hypridle.conf;
  };
}

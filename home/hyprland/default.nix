{ pkgs, ... }:

{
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

  home.packages = [ pkgs.playerctl ];

  services.hypridle.enable = true;

  systemd.user.services.hypridle.Service.KillMode = "process";

  services.awww.enable = true;

  services.hyprpolkitagent.enable = true;

  services.cliphist = {
    enable = true;
    allowImages = false;
    extraOptions = [ ];
  };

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

{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (osConfig) my;
  inherit (osConfig.services.xserver) xkb;

  toLua = lib.generators.toLua { };

  script =
    name: runtimeInputs: runtimeEnv:
    lib.getExe (
      pkgs.writeShellApplication {
        inherit name runtimeInputs runtimeEnv;
        bashOptions = [ ];
        text = builtins.readFile ./scripts/${name}.sh;
      }
    );

  # values the Lua config takes from Nix instead of hardcoding them
  generated = {
    inherit (my) terminal browser;
    cursorSize = config.home.pointerCursor.size;
    kbLayout = xkb.layout;
    kbVariant = xkb.variant;
    kbOptions = xkb.options;

    scripts = with pkgs; {
      autoClick = script "autoclick" [
        coreutils
        gnugrep
        libnotify
        procps
        ydotool
      ] { };
      mute = script "mute" [
        gnugrep
        libnotify
        pulseaudio
        wireplumber
      ] { SOUNDS = ./media; };
      print = script "print" [
        coreutils
        grim
        libnotify
        slurp
        wl-clipboard
      ] { };
      record =
        script "record"
          [
            config.programs.quickshell.package
            coreutils
            gnugrep
            libnotify
            libva-utils
            procps
            pulseaudio
            wf-recorder
          ]
          {
            RECORD_ENCODER = my.recording.encoder;
            RECORD_DEVICE = toString my.recording.device;
          };
    };
  };

  monitor =
    m:
    "hl.monitor(${
      toLua {
        inherit (m) output scale;
        mode = "${toString m.width}x${toString m.height}@${toString m.refresh}";
        position = "auto";
      }
    })";
in
{
  imports = [ ./hyprlock.nix ];

  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";

    extraConfig = ''
      require("conf.monitors")
      require("conf.environment")
      require("conf.appearance")
      require("conf.input")
      require("conf.keybinds")
      require("conf.windowrules")
    '';
  };

  home.packages = with pkgs; [
    brightnessctl
    grim
    hyprpicker
    libnotify
    playerctl
    slurp
    wf-recorder
    wl-clipboard
  ];

  services.hypridle = {
    enable = true;

    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({ action = \"enable\" })'";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = 300;
          on-timeout = "loginctl lock-session";
        }
      ];
    };
  };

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

    "hypr/conf/monitors.lua".text = lib.concatMapStringsSep "\n" monitor my.monitors + "\n";
    "hypr/conf/generated.lua".text = "return ${toLua generated}\n";
  };
}

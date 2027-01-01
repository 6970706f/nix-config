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
    inherit (my) apps;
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
      ] { SOUNDS = "${./media}"; }; # interpolated so the sounds are copied and kept as a dependency (toString would drop that)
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
            jq
            libnotify
            libva-utils
            osConfig.programs.hyprland.package
            procps
            pulseaudio
            util-linux
            wf-recorder
          ]
          {
            RECORD_ENCODER = my.recording.encoder;
            RECORD_DEVICE = toString my.recording.device;
          };
    };
  };

  # quickshell draws the lock screen; hyprlock takes over when quickshell isn't running,
  # doesn't answer, or doesn't get the compositor to confirm the lock within 2 s (an answered
  # IPC call alone doesn't mean the screens are covered)
  lockSession = pkgs.writeShellApplication {
    name = "lock-session";
    runtimeInputs = [
      config.programs.quickshell.package
      pkgs.coreutils
      pkgs.procps
    ];
    text = ''
      pidof hyprlock > /dev/null && exit 0
      # a frozen quickshell takes the call and never answers, and the client waits forever
      call() { timeout 1 quickshell ipc call lock "$1" 2> /dev/null; }
      if call lock; then
        deadline=$(($(date +%s%3N) + 2000))
        while (($(date +%s%3N) < deadline)); do
          [[ $(call isLocked) == true ]] && exit 0
          sleep 0.1
        done
        call abandon || true
      fi
      exec ${lib.getExe config.programs.hyprlock.package}
    '';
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
        lock_cmd = lib.getExe lockSession;
        before_sleep_cmd = "loginctl lock-session";
        # hold off suspend until the compositor reports the session locked, whichever
        # locker did it (hyprland-lock-notify)
        inhibit_sleep = 3;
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
    # only drops the extra image-type watcher: the main `wl-paste --watch cliphist store`
    # still stores an image when that's all the clipboard offers (screenshots from print.sh),
    # which is why the shell's clipboard has an image preview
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

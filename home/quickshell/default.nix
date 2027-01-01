{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  script =
    name: runtimeInputs: bashOptions:
    pkgs.writeShellApplication {
      inherit name runtimeInputs bashOptions;
      text = builtins.readFile ./scripts/${name}.sh;
    };

  # keeps copies of the wallpapers
  wallpaperCopies =
    name:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = with pkgs; [
        coreutils
        findutils
        imagemagick
      ];
      bashOptions = [ ];
      text = builtins.readFile ./scripts/wallpaper-copies.sh + builtins.readFile ./scripts/${name}.sh;
    };
  wallpaperGray = wallpaperCopies "wallpaper-gray";

  scripts = with pkgs; [
    (pkgs.writeShellApplication {
      name = "app-index";
      runtimeInputs = [
        coreutils
        findutils
      ];
      bashOptions = [ ];
      # depth and entries come from the launcher settings, as arguments; per-directory
      # limits stay declarative
      runtimeEnv.APP_INDEX_LIMITS = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (
          path: limit: "${toString limit}\t${path}"
        ) osConfig.my.fileIndex.entriesPerDirectory
      );
      text = builtins.readFile ./scripts/app-index.sh;
    })
    (script "clipboard-copy" [ cliphist wl-clipboard ] [ "pipefail" ])
    (script "clipboard-delete" [ cliphist ] [ ])
    (script "clipboard-preview-image" [ cliphist coreutils ] [ ])
    (script "clipboard-preview-text" [ cliphist coreutils ] [ ])
    (script "metrics-details" [ coreutils gawk getconf procps ] [ ])
    (script "monitor-mode" [ hyprland ] [ ])
    (script "network-connect" [ coreutils gnused networkmanager ] [ "errexit" "nounset" ])
    (script "network-status" [ coreutils gawk networkmanager ] [ ])
    (script "wallpaper-apply" [ awww wallpaperGray ] [ ])
    wallpaperGray
    (script "wallpaper-scan" [ coreutils findutils ] [ ])
    (wallpaperCopies "wallpaper-thumbnails")

    (pkgs.writers.writePython3Bin "bluetooth-agent" {
      libraries = [ pkgs.python3Packages.dbus-fast ];
      # dbus-fast reads D-Bus signatures from string annotations ("o", "u"), which flake8 sees as undefined names
      flakeIgnore = [
        "E501"
        "F821"
      ];
    } (builtins.readFile ./scripts/bluetooth-agent.py))

    # the theme manager's controller: the toggle asks it to change the mode
    config.my.theme.core
  ];

  # programs the QML runs directly, linked into scripts/ like the wrapped scripts so they come
  # from the store and not from whatever PATH the user service inherits. The system ones are
  # the system's own packages, so they match the running daemons.
  tools = {
    awww = lib.getExe pkgs.awww;
    brightnessctl = lib.getExe pkgs.brightnessctl;
    chmod = "${pkgs.coreutils}/bin/chmod";
    cliphist = lib.getExe pkgs.cliphist;
    curl = lib.getExe pkgs.curl;
    hyprctl = "${osConfig.programs.hyprland.package}/bin/hyprctl";
    loginctl = "${osConfig.systemd.package}/bin/loginctl";
    nmcli = "${osConfig.networking.networkmanager.package}/bin/nmcli";
    notify-send = "${pkgs.libnotify}/bin/notify-send";
    rm = "${pkgs.coreutils}/bin/rm";
    systemctl = "${osConfig.systemd.package}/bin/systemctl";
    systemd-run = "${osConfig.systemd.package}/bin/systemd-run";
    xdg-open = "${pkgs.xdg-utils}/bin/xdg-open";
  };

  largest = side: lib.foldl' lib.max 0 (map (monitor: monitor.${side}) osConfig.my.monitors);

  # values the QML takes from the Nix config instead of hardcoding them
  host = pkgs.writeText "Host.qml" ''
    pragma Singleton

    import Quickshell

    Singleton {
        readonly property string textFont: ${builtins.toJSON osConfig.my.shellFonts.text}
        readonly property string iconFont: ${builtins.toJSON osConfig.my.shellFonts.icons}
        readonly property var apps: ${builtins.toJSON osConfig.my.apps}
        readonly property string timeZone: ${builtins.toJSON osConfig.time.timeZone}
        // in pixels: the size of the black and white wallpapers
        readonly property string largestMonitor: "${toString (largest "width")}x${toString (largest "height")}"
        // runtime preferences (location, notifications, launcher…) are in Settings, with
        // their defaults in Schema
        readonly property string settingsFile: ${builtins.toJSON config.my.shell.settingsFile}
        readonly property var theme: ${
          builtins.toJSON {
            inherit (config.my.theme) stateFile defaultMode palettes;
          }
        }
    }
  '';

  shellConfig = pkgs.runCommand "quickshell-config" { } ''
    cp -r ${./config} $out
    chmod -R u+w $out
    mkdir -p $out/config
    cp ${host} $out/config/Host.qml
    cp ${config.my.shell.schema} $out/config/Schema.qml
    mkdir $out/scripts
    ${lib.concatMapAttrsStringSep "\n" (name: path: "ln -s ${path} $out/scripts/${name}") tools}
    ${lib.concatMapStringsSep "\n" (app: "ln -s ${lib.getExe app} $out/scripts/${app.name}") scripts}
  '';
in
{
  imports = [ ./settings.nix ];

  programs.quickshell = {
    enable = true;
    systemd.enable = true;
  };

  systemd.user.services.quickshell = {
    # the config is a store path behind a link, so quickshell never sees it change;
    # naming it here makes a rebuild with a new config restart the service
    Unit.X-Restart-Triggers = [ "${shellConfig}" ];
    Service.Environment = [
      "QS_ICON_THEME=${config.gtk.iconTheme.name}"
    ];
  };

  xdg.configFile."quickshell".source = shellConfig;
}

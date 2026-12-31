# Preferences the shell can change at runtime (the settings app, `qs ipc call settings …`).
#
# Three layers:
#   1. structural config stays Nix-only (my.monitors, my.font, my.apps, palettes, binds…);
#   2. my.shell.settings declares which keys may be overridden, with their type and default:
#      being in that attrset is what makes a key overridable, and the settings UI is built
#      from it. It reaches QML as config/Schema.qml;
#   3. overrides live in my.shell.settingsFile, a plain file Home Manager never manages, written
#      only by the shell's Settings singleton. It stores only keys that differ from the default,
#      so a default changed here still applies wherever it wasn't overridden.
# Bump settingsVersion when a key changes meaning, together with a migration in Settings.qml.
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;
  cfg = config.my.shell;

  setting = types.submodule {
    options = {
      type = mkOption {
        type = types.enum [
          "bool"
          "int"
          "number"
          "string"
          "enum"
          "stringList"
        ];
      };
      default = mkOption { type = types.anything; };
      min = mkOption {
        type = types.nullOr types.number;
        default = null;
      };
      max = mkOption {
        type = types.nullOr types.number;
        default = null;
      };
      choices = mkOption {
        type = types.listOf (types.either types.str types.int);
        default = [ ];
        description = "Allowed values of an enum, or of an int that only takes a few.";
      };
      pattern = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "JavaScript regular expression a string value has to match.";
      };
      group = mkOption {
        type = types.str;
        description = "Section of the settings app the key is shown in.";
      };
      label = mkOption { type = types.str; };
      description = mkOption {
        type = types.str;
        default = "";
      };
    };
  };

  schema = pkgs.writeText "Schema.qml" ''
    pragma Singleton

    import Quickshell

    // generated from my.shell.settings (home/quickshell/settings.nix)
    Singleton {
        readonly property int version: ${toString cfg.settingsVersion}
        readonly property var keys: ${builtins.toJSON cfg.settings}
    }
  '';
in
{
  options.my.shell = {
    settings = mkOption {
      type = types.attrsOf setting;
      default = { };
      description = "Preferences the shell lets the user override at runtime, keyed by a dotted name.";
    };

    settingsVersion = mkOption {
      type = types.ints.positive;
      default = 1;
      description = "Version of the settings file format; see the migration in config/Settings.qml.";
    };

    settingsFile = mkOption {
      type = types.str;
      readOnly = true;
      default = "${config.xdg.configHome}/quickshell-desktop/settings.json";
      description = "The overrides file. Only the shell writes it; Home Manager never manages it.";
    };

    schema = mkOption {
      type = types.package;
      readOnly = true;
      internal = true;
      default = schema;
    };
  };

  config = {
    my.shell.settings = {
      "weather.locationName" = {
        type = "string";
        default = osConfig.my.location.name;
        group = "Weather";
        label = "Location name";
      };
      "weather.latitude" = {
        type = "number";
        default = osConfig.my.location.latitude;
        min = -90;
        max = 90;
        group = "Weather";
        label = "Latitude";
      };
      "weather.longitude" = {
        type = "number";
        default = osConfig.my.location.longitude;
        min = -180;
        max = 180;
        group = "Weather";
        label = "Longitude";
      };

      "notifications.persistHistory" = {
        type = "bool";
        default = osConfig.my.notifications.persistHistory;
        group = "Notifications";
        label = "Keep history across restarts";
        description = "Off: history lives only in memory and the saved copy is deleted.";
      };
      "notifications.retentionDays" = {
        type = "int";
        default = osConfig.my.notifications.retentionDays;
        min = 0;
        group = "Notifications";
        label = "Days to keep saved notifications";
        description = "0 keeps them forever.";
      };
      "notifications.position" = {
        type = "enum";
        default = "notch";
        choices = [
          "notch"
          "corner"
        ];
        group = "Notifications";
        label = "Where they show";
        description = "In the notch, one at a time, or stacked in the top right corner.";
      };
      "notifications.duration" = {
        type = "int";
        default = 5;
        choices = [
          3
          5
          8
        ];
        group = "Notifications";
        label = "Seconds on screen";
        description = "For notifications that don't ask for a time of their own.";
      };

      "dock.pinned" = {
        type = "stringList";
        # desktop file names, without .desktop
        default = lib.unique [
          osConfig.my.apps.browser
          osConfig.my.apps.editor
          osConfig.my.apps.terminal
          "discord"
          "spotifast"
          osConfig.my.apps.fileManager
        ];
        group = "Dock";
        label = "Pinned applications";
        description = "Names of their .desktop files. Ones that aren't installed are left out.";
      };

      "launcher.searchUrl" = {
        type = "string";
        default = "https://www.google.com/search?q=%s";
        pattern = "^https?://.*%s";
        group = "Launcher";
        label = "Web search URL";
        description = "Used by the ? prefix; %s is replaced by the search terms.";
      };
      "launcher.searchDirectories" = {
        type = "stringList";
        default = [
          "~/Documents"
          "~/Downloads"
          "~/Projects"
          "~/Desktop"
          "~/Code"
          "~/Development"
          "~/dev"
          "~/src"
          "~/Work"
          "~/Pictures"
          "~/Videos"
          "~/Music"
          "~/Public"
          "~/Templates"
          "/etc/nixos"
        ];
        group = "Launcher";
        label = "Folders searched for files";
        description = "Missing folders are skipped; ~ is the home directory.";
      };
      "launcher.fileIndex.maxDepth" = {
        type = "int";
        default = osConfig.my.fileIndex.maxDepth;
        min = 1;
        max = 16;
        group = "Launcher";
        label = "Folder depth searched";
      };
      "launcher.fileIndex.maxEntries" = {
        type = "int";
        default = osConfig.my.fileIndex.maxEntries;
        min = 1;
        max = 5000;
        group = "Launcher";
        label = "Entries kept per folder";
      };

      "wallpaper.directory" = {
        type = "string";
        default = "~/Pictures/Wallpapers";
        group = "Wallpaper";
        label = "Wallpaper folder";
      };

      "recording.encoder" = {
        type = "enum";
        default = osConfig.my.recording.encoder;
        choices = lib.unique [
          osConfig.my.recording.encoder
          "h264_vaapi"
          "hevc_vaapi"
          "av1_vaapi"
          "libx264"
        ];
        group = "Recording";
        label = "Encoder";
        description = "A VA-API encoder falls back to libx264 when the GPU can't use it.";
      };
    };

    assertions = [
      {
        assertion = lib.all (name: !(lib.hasPrefix "quickshell-desktop" name)) (
          lib.attrNames config.xdg.configFile
        );
        message = "${cfg.settingsFile} belongs to the shell's Settings; Home Manager must not manage it.";
      }
      {
        assertion = lib.all (
          name:
          let
            key = cfg.settings.${name};
          in
          (key.type != "enum" && key.choices == [ ]) || lib.elem key.default key.choices
        ) (lib.attrNames cfg.settings);
        message = "my.shell.settings: a default has to be one of the choices.";
      }
    ];

    # the directory exists before the shell first writes to it (tmpfiles, not an HM link)
    systemd.user.tmpfiles.rules = [ "d ${dirOf cfg.settingsFile} 0700 - - -" ];
  };
}

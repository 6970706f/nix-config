{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  font = "${osConfig.my.font} ExtraLight";

  centered = {
    monitor = "";
    halign = "center";
    valign = "center";
  };

  # hyprlock colors from a palette color (#rrggbb) and an alpha, as rgba(rrggbbaa)
  hex = color: lib.removePrefix "#" color;
  alpha =
    value:
    let
      byte = builtins.floor (value * 255 + 0.5);
    in
    lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString byte));
  rgba = color: value: "rgba(${hex color}${alpha value})";

  # the lock screen of one mode; foreground over background at a few strengths
  lockSettings =
    p:
    let
      fg = rgba p.foreground;
    in
    {
      # grace is a command-line flag since hyprlock 0.9 (--grace) and already 0 by default
      general = {
        hide_cursor = true;
        ignore_empty_input = true;
      };

      background = [
        {
          monitor = "";
          color = rgba p.background 1.0;
        }
      ];

      label = [
        (
          centered
          // {
            text = "$TIME";
            color = fg 1.0;
            font_size = 110;
            font_family = font;
            position = "0, 160";
          }
        )
        (
          centered
          // {
            text = ''cmd[update:60000] echo "$(LC_ALL=C date +"%A, %d %B" | tr '[:upper:]' '[:lower:]')"'';
            color = fg 0.45;
            font_size = 14;
            font_family = font;
            position = "0, 70";
          }
        )
        (
          centered
          // {
            text = "$USER";
            color = fg 0.3;
            font_size = 11;
            font_family = font;
            position = "0, -120";
          }
        )
      ];

      input-field = [
        (
          centered
          // {
            size = "240, 44";
            outline_thickness = 1;
            rounding = 0;
            dots_size = "0.22";
            dots_spacing = "0.5";
            dots_center = true;

            outer_color = fg 0.35;
            inner_color = rgba p.background 1.0;
            font_color = fg 1.0;
            check_color = fg 1.0;
            fail_color = fg 1.0;
            capslock_color = fg 0.7;

            fade_on_empty = true;
            fade_timeout = 1500;
            hide_input = false;
            placeholder_text = ''<span foreground="##${hex p.foreground}${alpha (85.0 / 255)}">···</span>'';
            fail_text = ''<span foreground="##${hex p.foreground}">✕</span>'';

            position = "0, -60";
          }
        )
      ];
    };

  inherit (config.my.theme) palettes;

  configs = pkgs.linkFarm "hyprlock-configs" (
    lib.mapAttrsToList (mode: p: {
      name = "${mode}.conf";
      path = pkgs.writeText "hyprlock-${mode}.conf" (
        lib.hm.generators.toHyprconf {
          attrs = lockSettings p;
          inherit (config.programs.hyprlock) importantPrefixes;
        }
      );
    }) palettes
  );

  # hyprlock starts anew on every lock, so instead of an adapter it asks the theme manager
  # for the mode right then and opens with that mode's config
  themed = pkgs.writeShellApplication {
    name = "hyprlock";
    text = ''
      mode=$(${lib.getExe config.my.theme.core} get) || mode=${config.my.theme.defaultMode}
      config=${configs}/$mode.conf
      [[ -f $config ]] || config=${configs}/${config.my.theme.defaultMode}.conf
      exec ${lib.getExe pkgs.hyprlock} --config "$config" "$@"
    '';
  };
in
{
  # only the fallback: the lock screen is quickshell's (home/quickshell/config/modules/lock),
  # and hypridle starts hyprlock when quickshell can't answer
  programs.hyprlock = {
    enable = true;

    package = pkgs.symlinkJoin {
      name = "hyprlock-themed";
      # the first path wins, so bin/hyprlock is the wrapper
      paths = [
        themed
        pkgs.hyprlock
      ];
      meta.mainProgram = "hyprlock";
    };

    # ~/.config/hypr/hyprlock.conf, for hyprlock started without the wrapper
    settings = lockSettings palettes.${config.my.theme.defaultMode};
  };
}

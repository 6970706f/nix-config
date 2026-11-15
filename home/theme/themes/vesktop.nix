# Vesktop side of the themes: refact0r's Midnight (https://github.com/refact0r/midnight-discord,
# MIT), pinned below, with its color variables taken from the palettes. Midnight restyles
# Discord's layout and maps those variables onto Discord's own tokens for both of Discord's
# light and dark classes, so the mode shows whatever theme Discord itself is set to.
# Returns one stylesheet per mode, for the vesktop adapter.
{
  lib,
  pkgs,
  palettes,
}:

let
  # bump with the commit and its hash; build/midnight.css is the theme without its options
  midnight = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/refact0r/midnight-discord/95c451c274f73e09297f5076e74cad09a499e312/build/midnight.css";
    hash = "sha256-LcWdUJu35PHt+Tuezo19hY+vS52Ql+HL55ScQmyMOy8=";
  };

  header = pkgs.writeText "vesktop-theme-header.css" ''
    /**
     * @name Theme Manager
     * @description Midnight in the global ${lib.concatStringsSep "/" (lib.attrNames palettes)} mode (themectl). Written by the theme manager on every switch; edits are lost.
     * @author theme manager, refact0r (midnight)
     * @website https://github.com/refact0r/midnight-discord
     */
  '';

  # Midnight's own options, as its midnight.theme.css 2.1.1 sets them
  options = ''
    body {
      --font: 'figtree';
      --code-font: ''';
      font-weight: 400;

      --gap: 4px; /* midnight's default is 12px; panels sit closer together */
      --divider-thickness: 4px;
      --border-thickness: 1px;

      --animations: on;
      --list-item-transition: 0.2s ease;
      --dms-icon-svg-transition: 0.4s ease;
      --border-hover-transition: 0.2s ease;

      --top-bar-height: 12px; /* midnight ties it to --gap; kept at its usual size for the window controls */
      --top-bar-button-position: titlebar;
      --top-bar-title-position: off;
      --subtle-top-bar-title: off;

      --custom-window-controls: on;
      --window-control-size: 14px;

      --custom-dms-icon: custom;
      --dms-icon-svg-url: url('https://refact0r.github.io/midnight-discord/assets/Font_Awesome_5_solid_moon.svg');
      --dms-icon-svg-size: 90%;
      --dms-icon-color-before: var(--icon-subtle);
      --dms-icon-color-after: var(--white);
      --custom-dms-background: off;

      --background-image: off;
      --transparency-tweaks: off;
      --remove-bg-layer: off;
      --panel-blur: off;
      --bg-floating: var(--bg-3);

      --custom-chatbar: off;
      --chatbar-height: 47px;

      --small-user-panel: on;
    }
  '';

  # panels sit on the plain background and are told apart by their 1px borders;
  # accents are the foreground, only the status dots keep their colors. Text is one step
  # brighter than Midnight's scale, whose dimmest tone vanishes on pure black.
  colors = mode: p: ''
    :root {
      color-scheme: ${mode};
      --colors: on;

      --text-0: ${p.accentText};
      --text-1: ${p.text};
      --text-2: ${p.text};
      --text-3: ${p.text};
      --text-4: ${p.secondaryText};
      --text-5: ${p.mutedText};

      --bg-1: ${p.selected};
      --bg-2: ${p.hover};
      --bg-3: ${p.background};
      --bg-4: ${p.background};
      --hover: ${p.hover};
      --active: ${p.selected};
      --active-2: ${p.raised};
      --message-hover: ${p.hover};

      --accent-1: ${p.text};
      --accent-2: ${p.accent};
      --accent-3: ${p.accent};
      --accent-4: ${p.secondaryText};
      --accent-5: ${p.mutedText};
      --accent-new: ${p.accent};

      --offline: ${p.mutedText};

      --border-light: ${p.border};
      --border: ${p.border};
      --border-hover: ${p.raised};
      --button-border: ${p.border};
    }
  '';

  # spots where Discord or Midnight still fill with a grey or the accent; matched by class
  # prefix, since the hashed suffixes change with Discord updates
  fixes = ''
    /* corners: Discord's radius scale (4px to 32px, panels at 16px) cut to a slight rounding;
       --radius-round, for avatars and status dots, stays */
    :root {
      --radius-xs: 2px !important;
      --radius-sm: 3px !important;
      --radius-md: 4px !important;
      --radius-lg: 4px !important;
      --radius-xl: 6px !important;
      --radius-xxl: 8px !important;
    }

    /* Add Friend: Discord keeps its text white, so on the accent it vanished */
    #app-mount [class*="addFriend_"] {
      background-color: var(--bg-4) !important;
      border: var(--border-thickness) solid var(--border) !important;
      color: var(--text-1) !important;
    }
    #app-mount [class*="addFriend_"]:hover {
      background-color: var(--hover) !important;
      color: var(--text-1) !important;
    }
    #app-mount [class*="addFriend_"][aria-selected="true"] {
      background-color: var(--active) !important;
      color: var(--text-1) !important;
    }

    /* server folders: outlined instead of tinted with the folder color */
    [class*="isExpanded_"] [class*="folderGroupBackground_"] {
      background-color: transparent !important;
      border-color: var(--border) !important;
    }
    [class*="folderPreviewWrapper_"] {
      background-color: transparent !important;
      border: var(--border-thickness) solid var(--border);
    }
    [class*="folderIcon_"] {
      color: var(--text-1) !important;
    }

    /* Active Now cards: plain sections inside the card's border, buttons untouched */
    [class*="nowPlayingColumn_"] :is(div, header, section):not([role="button"], button) {
      background-color: transparent !important;
    }
  '';

  # Midnight sets the tokens it believes Discord no longer uses to loud named colors (lime,
  # magenta...) to spot them; some are still used (the search icon was lime). Each one gets
  # a neutral palette color picked from its name, in the same selectors as Midnight's own.
  placeholders =
    mode: p:
    pkgs.runCommand "vesktop-${mode}-placeholders.css" { } ''
      {
        echo 'body, .theme-dark:not(.custom-user-profile-theme), .theme-light:not(.custom-user-profile-theme) {'
        # comments dropped first: Midnight leaves e.g. the code syntax colors commented out
        awk '{
          out = ""
          while (length($0)) {
            if (incomment) {
              i = index($0, "*/"); if (i) { $0 = substr($0, i + 2); incomment = 0 } else $0 = ""
            } else {
              i = index($0, "/*")
              if (i) { out = out substr($0, 1, i - 1); $0 = substr($0, i + 2); incomment = 1 } else { out = out $0; $0 = "" }
            }
          }
          print out
        }' ${midnight} |
          grep -oE -- '--[a-z0-9-]+: *(lime|magenta|yellow|blue|red);' | cut -d: -f1 | sort -u |
          while read -r token; do
            case $token in
              *invert*) color='${p.accentText}' ;;
              *border* | *spine*) color='${p.border}' ;;
              *switch-background-active* | *checkbox-background-active* | *radio-foreground-active*) color='${p.accent}' ;;
              *thumb-icon*) color='${p.background}' ;;
              *input-icon*) color='${p.text}' ;;
              *icon* | *logo*) color='${p.secondaryText}' ;;
              *text* | *foreground* | *heading*) color='${p.text}' ;;
              *track*) color='transparent' ;;
              *thumb*) color='${p.raised}' ;;
              *backdrop* | *scrim* | *overlay*) color='color-mix(in srgb, ${p.background} 85%, transparent)' ;;
              *hover* | *pressed* | *active* | *selected*) color='${p.selected}' ;;
              *background* | *bg* | *gradient* | *fill* | *bar* | *tint*) color='${p.hover}' ;;
              *) color='${p.mutedText}' ;;
            esac
            echo "  $token: $color !important;"
          done
        echo '}'
      } > $out
    '';

  stylesheet =
    mode: p:
    pkgs.concatText "vesktop-${mode}.css" [
      header
      midnight
      (pkgs.writeText "vesktop-${mode}-overrides.css" (options + colors mode p + fixes))
      (placeholders mode p)
    ];
in
lib.mapAttrs stylesheet palettes

# Fluxer side of the themes: the look of the Vesktop theme (themes/vesktop.nix) rebuilt on
# Fluxer's own tokens. Midnight can't be reused as is, since it targets Discord's classes;
# Fluxer already frames its panels with 1px outlines, so the palette, corners and font are
# what make the two match. Every token is set on all of Fluxer's theme classes (dark, light,
# coal), so the mode shows whatever base theme Fluxer itself is set to.
# Returns one stylesheet per mode, for the fluxer adapter.
{
  lib,
  pkgs,
  palettes,
}:

let
  header = ''
    /**
     * @name Theme Manager
     * @description Vesktop's Midnight look in the global ${lib.concatStringsSep "/" (lib.attrNames palettes)} mode (themectl). Written by the theme manager on every switch; edits are lost.
     * @author theme manager
     */
  '';

  # Fluxer sets most tokens in `:root, .theme-dark`, `.theme-light` and `.theme-coal`, some of
  # them again as `html.theme-light`; these are also put on nested themed surfaces
  scope = ":root, html.theme-dark, html.theme-light, html.theme-coal, .theme-dark, .theme-light, .theme-coal";

  # the same roles as `colors` in themes/vesktop.nix: panels on the plain background, told
  # apart by 1px borders; text in three steps; the accent is the foreground. Only the status
  # dots, mentions and replies keep their colors.
  colors = mode: p: ''
    ${scope} {
      color-scheme: ${mode};

      /* Fluxer's greys are hsl(258, 10% * factor, …), a purple tint; 0 makes any token left
         below a plain grey. The status colors use it too, so they are spelled out. */
      --saturation-factor: 0 !important;
      --status-online: hsl(152, 72%, 40%) !important;
      --status-idle: hsl(45, 93%, 50%) !important;
      --status-dnd: hsl(0, 84%, 60%) !important;
      --status-danger: hsl(1, 77%, 55%) !important;
      --status-warning: hsl(45, 93%, 50%) !important;
      --text-warning: hsl(45, 93%, 55%) !important;
      --control-button-danger-text: hsl(1, 77%, 60%) !important;
      --control-button-danger-hover-bg: color-mix(in srgb, hsl(1, 77%, 60%) 20%, transparent) !important;

      --background-primary: ${p.background} !important;
      --background-secondary: ${p.background} !important;
      --background-secondary-lighter: ${p.background} !important;
      --background-secondary-alt: ${p.background} !important;
      --background-tertiary: ${p.background} !important;
      --background-channel-header: ${p.background} !important;
      --background-textarea: ${p.background} !important;
      --background-header-primary: ${p.hover} !important;
      --background-header-secondary: ${p.hover} !important;
      --background-header-primary-hover: ${p.selected} !important;
      --guild-list-foreground: ${p.hover} !important;
      --guilds-layout-item-bg: ${p.hover} !important;
      --guild-badge-surface: ${p.background} !important;
      --composer-surface-color: ${p.background} !important;
      --form-surface-background: ${p.background} !important;
      --message-preview-card-background: ${p.background} !important;
      --message-preview-card-border: ${p.border} !important;
      --message-preview-card-divider: ${p.border} !important;

      --background-modifier-hover: ${p.hover} !important;
      --background-modifier-selected: ${p.selected} !important;
      --background-modifier-accent: ${p.border} !important;
      --background-modifier-accent-focus: ${p.raised} !important;
      --surface-interactive-hover-bg: ${p.hover} !important;
      --surface-interactive-selected-bg: ${p.selected} !important;
      --surface-interactive-selected-color: ${p.text} !important;

      --border-color: ${p.border} !important;
      --border-color-hover: ${p.raised} !important;
      --border-color-focus: ${p.secondaryText} !important;
      --user-area-divider-color: ${p.border} !important;
      --floating-surface-ring-color: ${p.border} !important;
      --floating-surface-ring-color-strong: ${p.raised} !important;
      --skeleton-chrome-border-color: ${p.border} !important;

      --panel-control-bg: ${p.background} !important;
      --panel-control-border: ${p.border} !important;
      --panel-control-divider: ${p.border} !important;
      --panel-control-highlight: transparent !important;
      --control-button-normal-bg: transparent !important;
      --control-button-normal-text: ${p.secondaryText} !important;
      --control-button-hover-bg: ${p.hover} !important;
      --control-button-hover-text: ${p.text} !important;
      --control-button-active-bg: ${p.selected} !important;
      --control-button-active-text: ${p.text} !important;

      --text-primary: ${p.text} !important;
      --text-secondary: ${p.text} !important;
      --text-chat: ${p.text} !important;
      --text-primary-muted: ${p.secondaryText} !important;
      --text-chat-muted: ${p.secondaryText} !important;
      --text-tertiary: ${p.mutedText} !important;
      --text-tertiary-muted: ${p.mutedText} !important;
      --text-tertiary-secondary: ${p.mutedText} !important;
      --text-link: ${p.text} !important;
      --text-selection: color-mix(in srgb, ${p.text} 25%, transparent) !important;
      --interactive-active: ${p.text} !important;
      --interactive-muted: ${p.mutedText} !important;
      --code-text: ${p.text} !important;
      --code-inline-bg: ${p.hover} !important;
      --code-block-bg: ${p.background} !important;
      --code-block-border: ${p.border} !important;

      --brand-primary: ${p.accent} !important;
      --brand-secondary: ${p.accent} !important;
      --brand-primary-foreground: ${p.accent} !important;
      --brand-primary-light: ${p.secondaryText} !important;
      --brand-primary-fill: ${p.accentText} !important;
      --brand-primary-light-fill: ${p.accentText} !important;
      --brand-primary-shade: ${p.mutedText} !important;
      --brand-tint: ${p.selected} !important;
      --brand-tint-hover: ${p.raised} !important;
      --brand-tint-border: ${p.accent} !important;
      --accent-primary: ${p.accent} !important;
      --accent-purple: ${p.secondaryText} !important;
      --accent-info: ${p.secondaryText} !important;
      --text-on-brand-primary: ${p.accentText} !important;
      --text-on-brand-primary-light: ${p.accentText} !important;
      --text-on-brand-tint: ${p.text} !important;

      --button-primary-fill: ${p.accent} !important;
      --button-primary-active-fill: ${p.secondaryText} !important;
      --button-primary-text: ${p.accentText} !important;
      --button-secondary-fill: ${p.hover} !important;
      --button-secondary-active-fill: ${p.selected} !important;
      --button-secondary-text: ${p.text} !important;
      --button-secondary-active-text: ${p.text} !important;
      --button-outline-border: 1px solid ${p.border} !important;
      --button-outline-active-border: 1px solid ${p.raised} !important;
      --button-outline-active-fill: ${p.hover} !important;
      --button-outline-text: ${p.text} !important;
      --button-ghost-text: ${p.text} !important;
      --button-inverted-fill: ${p.text} !important;
      --button-inverted-text: ${p.background} !important;

      --scrollbar-thumb-bg: ${p.raised} !important;
      --scrollbar-thumb-bg-hover: ${p.mutedText} !important;
      --scrollbar-track-bg: transparent !important;

      /* Midnight drops elevation; floating surfaces are told apart by their ring */
      --shadow-sm: none !important;
      --shadow-md: none !important;
      --shadow-lg: none !important;
      --shadow-xl: none !important;
    }
  '';

  # the shape of the Vesktop theme: Figtree (in fonts.packages, so nothing is fetched),
  # Discord's corners cut to 2–8px there and the same here, circles kept
  look = ''
    ${scope} {
      --font-sans-primary: "Figtree" !important;

      --radius-sm: 2px !important;
      --radius-md: 3px !important;
      --radius-lg: 4px !important;
      --radius-xl: 6px !important;
      --radius-2xl: 8px !important;
      --outline-frame-radius-native: 4px !important;
    }
  '';

  # spots that don't go through the tokens; matched by class prefix, since the hashed
  # suffixes change with Fluxer updates
  fixes = ''
    /* sliders: a fixed blue gradient, made a plain accent fill */
    [class*="Slider.module__barFill___"] {
      background: var(--brand-primary) !important;
      box-shadow: none !important;
    }
  '';

  stylesheet =
    mode: p:
    pkgs.writeText "fluxer-${mode}.css" (header + colors mode p + look + fixes);
in
lib.mapAttrs stylesheet palettes

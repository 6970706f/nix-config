# Spotifast side of the themes: one palette file per mode, in the format of its themes
# folder (https://spotifast.app, "Custom themes"). Spotifast's buttons and fields have no
# outline, only their surface fill, so surface takes the neutral hover tone; window,
# panels and popups stay the pure background.
{ lib, palettes }:

lib.mapAttrs (mode: p: {
  base = mode;
  colors = {
    window = p.background;
    panel = p.surface;
    overlay = p.surface;
    surface = p.hover;
    surface_hover = p.raised;
    surface_active = p.selected;
    outline = p.border;
    text = p.text;
    secondary = p.secondaryText;
    dim = p.mutedText;
    accent = p.accent;
    accent_hover = p.secondaryText;
    on_accent = p.accentText;
    danger = p.error;
    warning = p.warning;
    # popups are told apart by their outline, not a shadow
    shadow = "#00000000";
  };
}) palettes

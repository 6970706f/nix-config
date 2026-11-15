{
  config,
  lib,
  pkgs,
  ...
}:

let
  # the files Home Manager's gtk module generates; written by the adapter instead, as
  # Home Manager's text plus the theme lines (home/default.nix leaves the theme unset)
  gtk3 = config.xdg.configFile."gtk-3.0/settings.ini";
  gtk4 = config.xdg.configFile."gtk-4.0/settings.ini";
  gtk2 = config.home.file.${config.gtk.gtk2.configLocation};
in
{
  home.packages = [ pkgs.flat-remix-gtk ];

  xdg.configFile."gtk-3.0/settings.ini".enable = lib.mkForce false;
  xdg.configFile."gtk-4.0/settings.ini".enable = lib.mkForce false;
  home.file.${config.gtk.gtk2.configLocation}.enable = lib.mkForce false;

  my.theme.adapters.gtk.package = pkgs.writeShellApplication {
    name = "theme-adapter-gtk";
    runtimeInputs = with pkgs; [
      coreutils
      dconf
      jq
    ];
    # exit codes carry the result (see ../../README.md), so failures are handled by hand
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      GTK_CONFIG = config.xdg.configHome;
      GTK2_RC = config.gtk.gtk2.configLocation;
      GTK3_BASE = gtk3.source;
      GTK4_BASE = gtk4.source;
      GTK2_BASE = gtk2.source;
      GTK_THEME_DIR = "${pkgs.flat-remix-gtk}/share/themes";
      GTK_THEMES = pkgs.writeText "gtk-themes.json" (builtins.toJSON (import ../../themes/gtk.nix));
    };
    text = builtins.readFile ./gtk.sh;
  };
}

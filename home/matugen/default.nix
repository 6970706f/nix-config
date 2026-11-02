{ pkgs, ... }:

let
  theme = "${pkgs.flat-remix-gtk}/share/themes/Flat-Remix-GTK-White-Darkest";

  # A single directory, because Theme.qml and gtk-wallpaper-colors find everything relative
  # to it. The assets and the recolored CSS come from the same package GTK uses.
  matugenConfig = pkgs.runCommand "matugen-config" { } ''
    cp -r ${./config} $out
    chmod -R u+w $out
    ln -s ${theme} $out/gtk/base
    for version in 3.0 4.0; do
      sed -E -f ${./config/gtk/colors.sed} ${theme}/gtk-$version/gtk.css \
        > $out/templates/gtk/gtk-$version.css
    done
  '';
in
{
  xdg.configFile."matugen".source = matugenConfig;
}

{
  config,
  lib,
  pkgs,
  ...
}:

let
  themes = import ../../themes/fluxer.nix {
    inherit lib pkgs;
    inherit (config.my.theme) palettes;
  };
in
{
  # the stylesheet uses Figtree, the font of the Vesktop theme; it is installed system wide
  # (fonts.packages in modules/desktop.nix), so nothing is fetched at run time
  my.theme.adapters.fluxer.package = pkgs.writeShellApplication {
    name = "theme-adapter-fluxer";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      gnugrep
    ];
    # exit codes carry the result (see ../../README.md), so failures are handled by hand
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      FLUXER_CONFIG = "${config.xdg.configHome}/fluxer";
      # listed in Fluxer's theme library under the @name inside it, "Theme Manager"
      FLUXER_THEME_FILE = "theme-manager.css";
      FLUXER_THEMES = pkgs.linkFarm "fluxer-themes" (
        lib.mapAttrsToList (mode: path: {
          name = "${mode}.css";
          inherit path;
        }) themes
      );
    };
    text = builtins.readFile ./fluxer.sh;
  };
}

{
  config,
  lib,
  pkgs,
  ...
}:

let
  themes = import ../../themes/vesktop.nix {
    inherit lib pkgs;
    inherit (config.my.theme) palettes;
  };
in
{
  my.theme.adapters.vesktop.package = pkgs.writeShellApplication {
    name = "theme-adapter-vesktop";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      gnugrep
      jq
    ];
    # exit codes carry the result (see ../../README.md), so failures are handled by hand
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      VESKTOP_CONFIG = "${config.xdg.configHome}/vesktop";
      # listed in Vencord's Themes tab under the @name inside it, "Theme Manager"
      VESKTOP_THEME_FILE = "theme-manager.css";
      VESKTOP_THEMES = pkgs.linkFarm "vesktop-themes" (
        lib.mapAttrsToList (mode: path: {
          name = "${mode}.css";
          inherit path;
        }) themes
      );
    };
    text = builtins.readFile ./vesktop.sh;
  };
}

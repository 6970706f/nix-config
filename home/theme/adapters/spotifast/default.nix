{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  palettes = import ../../themes/spotifast.nix {
    inherit lib;
    inherit (config.my.theme) palettes;
  };
in
{
  my.theme.adapters.spotifast.package = pkgs.writeShellApplication {
    name = "theme-adapter-spotifast";
    runtimeInputs = with pkgs; [
      coreutils
      jq
      # the installed one (home/packages.nix), for reload-themes on the open window
      inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
    # exit codes carry the result (see ../../README.md), so failures are handled by hand
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      SPOTIFAST_CONFIG = "${config.xdg.configHome}/spotifast";
      # listed in Spotifast's theme picker by this name, without .json
      SPOTIFAST_THEME_FILE = "Theme Manager.json";
      SPOTIFAST_THEMES = pkgs.writeText "spotifast-themes.json" (builtins.toJSON palettes);
    };
    text = builtins.readFile ./spotifast.sh;
  };
}

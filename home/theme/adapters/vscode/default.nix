{
  config,
  lib,
  pkgs,
  ...
}:

let
  themes = import ../../themes/vscode.nix {
    inherit lib;
    inherit (config.my.theme) palettes;
  };
in
{
  my.theme.adapters.vscode.package = pkgs.writeShellApplication {
    name = "theme-adapter-vscode";
    runtimeInputs = with pkgs; [
      coreutils
      jq
      procps
    ];
    # exit codes carry the result (see ../../README.md), so failures are handled by hand
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      VSCODE_SETTINGS = "${config.xdg.configHome}/Code/User/settings.json";
      VSCODE_THEMES = pkgs.writeText "vscode-themes.json" (builtins.toJSON themes);
    };
    text = builtins.readFile ./vscode.sh;
  };
}

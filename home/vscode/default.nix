{
  config,
  lib,
  pkgs,
  ...
}:

let
  settings = import ./settings.nix;
  settingsFile = (pkgs.formats.json { }).generate "vscode-settings.json" settings;
  settingsPath = "${config.xdg.configHome}/Code/User/settings.json";

  # keys the theme manager's vscode adapter changes at runtime (home/theme/themes/vscode.nix)
  themeKeys =
    builtins.attrNames
      (import ../theme/themes/vscode.nix {
        inherit lib;
        inherit (config.my.theme) palettes;
      }).dark;

  # settings.json is a plain file instead of a link to the store, so the theme manager can
  # switch the color theme. Each rebuild rewrites it from settings.nix, keeping only the
  # current values of the theme keys; edits made in VS Code's UI last until then.
  writeSettings = pkgs.writeShellScript "vscode-settings" ''
    settings=${lib.escapeShellArg settingsPath}
    current='{}'
    if [[ -s $settings ]]; then
      current=$(< "$settings")
    fi
    if ! merged=$(${lib.getExe pkgs.jq} --slurpfile base ${settingsFile} \
      --argjson keep ${lib.escapeShellArg (builtins.toJSON themeKeys)} \
      '$base[0] + with_entries(select(.key | IN($keep[])))' <<< "$current"); then
      merged=$(< ${settingsFile})
    fi
    if [[ -L $settings || $merged != "$current" ]]; then
      mkdir -p "$(dirname "$settings")"
      tmp=$(mktemp "$settings.XXXXXX")
      printf '%s\n' "$merged" > "$tmp"
      mv -f "$tmp" "$settings"
    fi
  '';
in
{
  programs.vscode = {
    enable = true;

    package = pkgs.unstable.vscode;

    mutableExtensionsDir = false;

    profiles.default.extensions = import ./extensions.nix { inherit pkgs; };
  };

  assertions = [
    {
      assertion = lib.all (key: !(settings ? ${key})) themeKeys;
      message = "home/vscode/settings.nix: ${lib.concatStringsSep ", " themeKeys} belong to the theme manager.";
    }
  ];

  home.activation.vscodeSettings = lib.hm.dag.entryBetween [ "themeManager" ] [ "linkGeneration" ] ''
    run ${writeSettings}
  '';
}

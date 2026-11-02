{
  config,
  lib,
  pkgs,
  ...
}:

let
  # writeShellApplication turns on errexit, nounset and pipefail by default. Each script lists
  # only the options it was written for: pipefail would abort network-connect when the
  # temporary profile doesn't exist yet, and errexit would cut the metrics short.
  script =
    name: runtimeInputs: bashOptions:
    pkgs.writeShellApplication {
      inherit name runtimeInputs bashOptions;
      text = builtins.readFile ./scripts/${name}.sh;
    };

  scripts = with pkgs; [
    (script "app-index" [ coreutils findutils ] [ ])
    (script "battery-status" [ coreutils ] [ ])
    (script "center-terminal" [ coreutils hyprland ] [ ])
    (script "clipboard-copy" [ cliphist wl-clipboard ] [ "pipefail" ])
    (script "clipboard-delete" [ cliphist ] [ ])
    (script "clipboard-preview-image" [ cliphist coreutils ] [ ])
    (script "clipboard-preview-text" [ cliphist coreutils ] [ ])
    (script "metrics-details" [ coreutils gawk getconf procps ] [ ])
    (script "network-connect" [ coreutils networkmanager ] [ "errexit" "nounset" ])
    (script "network-status" [ coreutils gawk networkmanager ] [ ])
    (script "wallpaper-apply" [ awww coreutils hyprland jq libnotify ] [ ])
    (script "wallpaper-scan" [ coreutils findutils ] [ ])
  ];

  # A single directory, so the QML reaches its scripts through Quickshell.shellPath.
  shellConfig = pkgs.runCommand "quickshell-config" { } ''
    cp -r ${./config} $out
    chmod -R u+w $out
    mkdir $out/scripts
    ln -s ${pkgs.bluez}/bin/bluetoothctl $out/scripts/bluetoothctl
    ${lib.concatMapStringsSep "\n" (app: "ln -s ${lib.getExe app} $out/scripts/${app.name}") scripts}
  '';
in
{
  programs.quickshell = {
    enable = true;
    systemd.enable = true;
  };

  # Without this Qt finds no icon theme, so names like "folder" don't resolve.
  systemd.user.services.quickshell.Service.Environment = [
    "QS_ICON_THEME=${config.gtk.iconTheme.name}"
  ];

  xdg.configFile."quickshell".source = shellConfig;
}

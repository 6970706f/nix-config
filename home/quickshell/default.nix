{
  config,
  lib,
  pkgs,
  ...
}:

let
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
    (script "monitor-mode" [ hyprland ] [ ])
    (script "network-connect" [ coreutils networkmanager ] [ "errexit" "nounset" ])
    (script "network-status" [ coreutils gawk networkmanager ] [ ])
    (script "wallpaper-apply" [ awww coreutils hyprland jq libnotify ] [ ])
    (script "wallpaper-scan" [ coreutils findutils ] [ ])
  ];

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

  systemd.user.services.quickshell.Service.Environment = [
    "QS_ICON_THEME=${config.gtk.iconTheme.name}"
  ];

  xdg.configFile."quickshell".source = shellConfig;
}

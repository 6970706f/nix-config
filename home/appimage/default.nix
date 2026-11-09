{ pkgs, ... }:

let
  osuLauncher = pkgs.writeShellApplication {
    name = "osu";

    runtimeInputs = [
      pkgs.appimage-run
    ];

    text = ''
      export LD_LIBRARY_PATH="${pkgs.icu}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

      exec appimage-run "$HOME/Applications/osu.AppImage" "$@"
    '';
  };

in
{
  home.packages = [
    osuLauncher
  ];

  xdg.desktopEntries.osu = {
    name = "osu!";
    comment = "Rhythm Game";
    exec = "osu %U";
    icon = "osu";
    type = "Application";
    terminal = false;
    categories = [ "Game" ];
    startupNotify = true;
  };
}

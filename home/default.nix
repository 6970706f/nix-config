{ osConfig, pkgs, ... }:

let
  browser = "${osConfig.my.apps.browser}.desktop";
in
{
  imports = [
    ./hyprland
    ./zsh
    ./packages.nix
    ./kitty
    ./quickshell
    ./vscode
    ./appimage
  ];

  home.stateVersion = "26.05";

  home.sessionVariables.EDITOR = osConfig.my.apps.terminalEditor;

  gtk = {
    enable = true;

    theme = {
      name = "Flat-Remix-GTK-White-Darkest";
      package = pkgs.flat-remix-gtk;
    };

    iconTheme = {
      name = "Flat-Remix-Black-Dark";
      package = pkgs.flat-remix-icon-theme;
    };

    colorScheme = "dark";
  };

  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;

    gtk.enable = true;
    x11.enable = true;
  };

  xdg.mimeApps = {
    enable = true;

    defaultApplications = {
      "text/html" = browser;
      "application/xhtml+xml" = browser;
      "x-scheme-handler/http" = browser;
      "x-scheme-handler/https" = browser;
      "x-scheme-handler/about" = browser;
      "x-scheme-handler/unknown" = browser;
    };
  };
}

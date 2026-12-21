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
    ./theme
    ./vscode
  ];

  home.stateVersion = "26.05";

  home.sessionVariables.EDITOR = osConfig.my.apps.terminalEditor;
  home.sessionVariables.GOPATH = "$HOME/.local/share/go";

  # the theme and the light/dark preference follow the global mode: the theme manager's
  # gtk adapter sets them (home/theme/adapters/gtk)
  gtk = {
    enable = true;

    iconTheme = {
      name = "Flat-Remix-Black-Dark";
      package = pkgs.flat-remix-icon-theme;
    };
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

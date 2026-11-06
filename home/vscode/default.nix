{ config, pkgs, ... }:

{
  programs.vscode = {
    enable = true;

    package = unstable.vscode;

    mutableExtensionsDir = false;

    profiles.default = {
      extensions = import ./extensios.nix { inherit pkgs; };
      userSettings = import ./settings.nix;
    };
  };
}

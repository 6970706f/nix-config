{ pkgs, inputs, ... }:

{
  programs.vscode = {
    enable = true;

    package = pkgs.unstable.vscode;

    mutableExtensionsDir = false;

    profiles.default = {
      extensions = import ./extensions.nix { inherit pkgs; };
      userSettings = import ./settings.nix;
    };
  };
}

{ pkgs, ... }:

let
  nixpkgsExtensions = with pkgs.vscode-extensions; [
    ms-vscode.cpptools
    ms-vscode.cpptools-extension-pack
    ms-vscode.cmake-tools
    jnoortheen.nix-ide
    tomoki1207.pdf
  ];

  marketplaceExtensions = with pkgs.nix-vscode-extensions.vscode-marketplace; [
    artlaman.chalice-icon-theme
    viktorqvarfordt.vscode-pitch-black-theme
    anthropic.claude-code
  ];
in
nixpkgsExtensions ++ marketplaceExtensions

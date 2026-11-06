{ pkgs, ... }:

with pkgs.vscode-extensions; [
  ms-vscode.cpptools
  ms-vscode.cpp-devtools
  ms-vscode.cpptools-extension-pack
  ms-vscode.cpptools-themes
  ms-vscode.cmake-tools
  
  artlaman.chalice-icon-theme
  viktorqvarfordt.vscode-pitch-black-theme

  tomoki1207.pdf

  jnoortheen.nix-ide
]

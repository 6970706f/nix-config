# One module per adapter (<app>/default.nix registers my.theme.adapters.<app>, with its
# script beside it). The contract is in ../README.md.
{
  imports = [
    ./gtk
    ./spotifast
    ./vesktop
    ./vscode
  ];
}

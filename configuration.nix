{ ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./modules/boot.nix
    ./modules/locale.nix
    ./modules/nix.nix
    ./modules/network.nix
    ./modules/services.nix
    ./modules/users.nix
    ./modules/desktop.nix
    ./modules/audio.nix
  ];

  # Keep unchanged when upgrading NixOS
  system.stateVersion = "26.05";
}

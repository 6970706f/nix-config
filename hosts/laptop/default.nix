{ username, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  home-manager.users.${username}.imports = [ ./home.nix ];

  system.stateVersion = "26.05";
}

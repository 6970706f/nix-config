{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  my.monitors = [
    {
      output = "eDP-1";
      width = 1920;
      height = 1080;
    }
  ];

  system.stateVersion = "26.05";
}

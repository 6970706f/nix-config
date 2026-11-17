{ config, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  home-manager.users.${config.my.user}.my.theme.defaultMode = "light";

  my.monitors = [
    {
      output = "eDP-1";
      width = 1920;
      height = 1080;
    }
  ];

  # no disk swap on this machine (swapDevices = [ ]), so compressed swap in RAM
  # plus one build at a time keeps big builds from exhausting memory. zram can't
  # back hibernation; that would need a swap partition/file and resumeDevice.
  zramSwap.enable = true;

  # "cores" is a hint to each build; some builders ignore it
  nix.settings = {
    max-jobs = 1;
    cores = 2;
  };

  system.stateVersion = "26.05";
}

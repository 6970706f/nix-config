{
  imports = [
    ./hardware-configuration.nix
    ../../modules
  ];

  my.monitors = [
    {
      output = "DP-3";
      width = 3440;
      height = 1440;
      refresh = 120;
    }
  ];

  # the AMI firmware keeps its own "UEFI OS" entry (\EFI\BOOT\BOOTX64.EFI) at the
  # top of BootOrder, so grub has to live at the fallback path or systemd-boot's
  # leftover copy there keeps winning
  my.grub.removableEfi = true;

  # 3 jobs x 4 cores = the 12 threads of this CPU
  nix.settings = {
    max-jobs = 3;
    cores = 4;
  };

  system.stateVersion = "26.05";
}

{
  boot.loader.systemd-boot = {
    enable = true;
    # /boot is small, and old generations pile up kernels there.
    configurationLimit = 20;
  };
  boot.loader.efi.canTouchEfiVariables = true;
}

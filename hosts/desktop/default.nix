{ lib, ... }:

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
      refresh = 144;
    }
  ];

  # the only GPU (Radeon RX 7600); vainfo lists H.264 VAEntrypointEncSlice on it
  my.recording.device = "/dev/dri/by-path/pci-0000:03:00.0-render";

  # the AMI firmware keeps its own "UEFI OS" entry (\EFI\BOOT\BOOTX64.EFI) at the
  # top of BootOrder, so grub has to live at the fallback path or systemd-boot's
  # leftover copy there keeps winning
  boot.loader.grub.efiInstallAsRemovable = true;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # nominal ceiling: up to 3 derivations at once, each told it may use 4 cores
  # (the CPU has 12 threads). Builders don't always honour "cores" and RAM
  # (15 GiB) can run out first, so lower these if big builds start swapping.
  nix.settings = {
    max-jobs = 3;
    cores = 4;
  };

  system.stateVersion = "26.05";
}

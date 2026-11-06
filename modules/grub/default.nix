{ config, pkgs, ... }:

let
  # grub runs at the primary display's native mode and the theme is laid out for it
  primary = builtins.head config.my.monitors;
in
{
  assertions = [
    {
      assertion = !config.boot.loader.systemd-boot.enable;
      message = "modules/grub replaces systemd-boot; disable boot.loader.systemd-boot.";
    }
  ];

  boot.loader.efi.canTouchEfiVariables = !config.my.grub.removableEfi;

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = config.my.grub.removableEfi;
    device = "nodev";
    configurationLimit = 20;
    splashImage = null;
    gfxmodeEfi = "${toString primary.width}x${toString primary.height},auto";

    theme = pkgs.callPackage ./theme.nix { inherit (primary) height; };
  };
}

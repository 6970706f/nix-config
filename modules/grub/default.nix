{ config, pkgs, ... }:

let
  cfg = config.my.grub;
in
{
  assertions = [
    {
      assertion = !config.boot.loader.systemd-boot.enable;
      message = "modules/grub replaces systemd-boot; disable boot.loader.systemd-boot.";
    }
  ];

  boot.loader.efi.canTouchEfiVariables = !cfg.removableEfi;

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = cfg.removableEfi;
    device = "nodev";
    configurationLimit = 20;
    splashImage = null;
    gfxmodeEfi = "${cfg.mode},auto";

    theme = pkgs.callPackage ./theme.nix { height = cfg.themeHeight; };
  };
}

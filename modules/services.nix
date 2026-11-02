{
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  virtualisation.libvirtd.enable = true;

  programs.steam.enable = true;
  programs.ydotool.enable = true;
  programs.virt-manager.enable = true;

  programs.direnv.enable = true;

  services.flatpak.enable = true;
  services.gnome.gnome-keyring.enable = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
}

{ lib, ... }:
{
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  virtualisation.libvirtd.enable = true;
  # the libvirtd module always puts cloud-hypervisor on virtchd's PATH, and cloud-hypervisor 53.1
  # is marked insecure (GHSA-v7p5-939x-236r); VMs here use QEMU, so keep it out of the system.
  # Remove once nixpkgs gates it or ships a fixed version.
  systemd.services.virtchd.path = lib.mkForce [ ];

  # also turns on services.pipewire.alsa.support32Bit and 32-bit graphics for games
  programs.steam.enable = true;
  programs.ydotool.enable = true;
  programs.virt-manager.enable = true;
  programs.wireshark.enable = true;

  programs.direnv.enable = true;

  # deliberately imperative: only the runtime is declared here. After a fresh install:
  #   flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  #   flatpak install flathub org.vinegarhq.Sober
  services.flatpak.enable = true;
  services.gnome.gnome-keyring.enable = true;

  # battery level and charge state for the shell (Quickshell.Services.UPower); on a machine
  # without a battery it just reports none
  services.upower.enable = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
}

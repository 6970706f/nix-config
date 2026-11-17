{ config, pkgs, ... }:

{
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
  };

  users.users.${config.my.user} = {
    isNormalUser = true;
    description = config.my.user;

    extraGroups = [
      "networkmanager"
      "wheel"
      "ydotool"
      "libvirtd"
      "wireshark"
    ];

    shell = pkgs.zsh;
  };
}

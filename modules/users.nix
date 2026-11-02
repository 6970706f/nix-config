{ pkgs, username, ... }:

{
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
  };

  users.users.${username} = {
    isNormalUser = true;
    description = username;

    extraGroups = [
      "networkmanager"
      "wheel"
      "ydotool"
      "libvirtd"
    ];

    shell = pkgs.zsh;
  };
}

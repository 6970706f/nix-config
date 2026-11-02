{ pkgs, username, ... }:

{
  programs.zsh = {
    enable = true;
    # Home Manager already runs compinit.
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

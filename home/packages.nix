{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    git
    vim
    wget
    tree
    zip
    unzip
    btop
    unstable.claude-code
    bubblewrap
    unstable.discord   
    gopls
    nwg-look
    go
    librewolf
    firefox

    vesktop
    seahorse
    file-roller

    pulseaudio
    mpv

    inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default

    eog
    yt-dlp
    obsidian
    unstable.fetch
    nil
    pavucontrol
    unstable.osu-lazer-bin
    wireshark
    mangohud
    unstable.goverlay
    gimp
  ];
}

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
    unstable.codex
    bubblewrap

    nwg-look

    librewolf
    firefox

    vesktop
    seahorse
    file-roller

    pulseaudio
    mpv

    inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.nixblend.packages.${pkgs.stdenv.hostPlatform.system}.default

    eog
    yt-dlp
    obsidian
    unstable.fetch
    nil
    pavucontrol
    unstable.osu-lazer-bin
    wireshark
    cisco-packet-tracer_9
  ];
}

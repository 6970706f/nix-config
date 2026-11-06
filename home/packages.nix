{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    git
    vim
    unstable.vscode
    wget
    tree
    zip
    unzip
    btop
    unstable.claude-code
    unstable.codex
    bubblewrap

    hyprlock
    nwg-look
    hyprpicker
    cliphist
    wl-clipboard
    libnotify
    brightnessctl
    hypridle

    librewolf
    firefox

    wf-recorder
    slurp
    grim

    awww

    vesktop
    seahorse
    file-roller

    pulseaudio
    mpv

    inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.nixblend.packages.${pkgs.stdenv.hostPlatform.system}.default

    eog
    yt-dlp
    unstable.matugen
    obsidian
    unstable.fetch
  ];
}

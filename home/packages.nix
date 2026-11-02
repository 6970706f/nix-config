{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    # Desenvolvimento e linha de comando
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

    # Ambiente gráfico e ferramentas do Hyprland
    hyprlock
    nwg-look
    hyprpicker
    cliphist
    wl-clipboard
    libnotify
    brightnessctl
    hypridle

    # Navegadores
    librewolf
    firefox

    # Captura de tela e gravação
    wf-recorder
    slurp
    grim

    # Wallpaper
    awww

    # Aplicativos pessoais
    vesktop
    seahorse
    file-roller

    # Audio/Video
    pulseaudio
    mpv

    # Spotifast e Nixblend vêm de inputs do flake
    inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.nixblend.packages.${pkgs.stdenv.hostPlatform.system}.default

    # Outros
    eog
    yt-dlp
    unstable.matugen
    obsidian
  ];
}

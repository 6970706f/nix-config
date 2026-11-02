{ pkgs, username, ... }:

{
  # Hyprland and the graphical session.
  programs.hyprland.enable = true;

  # hyprlock comes from Home Manager; without its own service it authenticates through su.
  security.pam.services.hyprlock = { };

  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
    };

    autoLogin = {
      enable = true;
      user = username;
    };

    defaultSession = "hyprland";
  };

  # Fonts are system-wide because the graphical session and lock screen use them.
  fonts.packages = with pkgs; [
    inter
    jetbrains-mono
    nerd-fonts.jetbrains-mono
    noto-fonts
    roboto
  ];

  fonts.fontconfig = {
    defaultFonts = {
      monospace = [
        "JetBrainsMono Nerd Font"
        "JetBrains Mono"
      ];

      sansSerif = [
        "Inter"
        "Roboto"
        "Noto Sans"
        "Liberation Sans"
      ];

      serif = [
        "Noto Serif"
        "Liberation Serif"
      ];

      emoji = [
        "Noto Color Emoji"
      ];
    };

    useEmbeddedBitmaps = true;
  };

  # Thunar integration with archive handling, removable media and thumbnails.
  programs.thunar = {
    enable = true;

    plugins = with pkgs; [
      thunar-archive-plugin
      thunar-volman
    ];
  };

  services.gvfs.enable = true;
  services.tumbler.enable = true;
}

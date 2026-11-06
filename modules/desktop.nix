{
  config,
  lib,
  pkgs,
  ...
}:

let
  sddmTheme = pkgs.runCommand "sddm-theme-hyprlock" { } ''
    mkdir -p $out/share/sddm/themes
    cp -r ${./sddm-theme} $out/share/sddm/themes/hyprlock
    chmod u+w $out/share/sddm/themes/hyprlock
    printf '[General]\nuser=%s\nfont=%s\n' ${config.my.user} ${lib.escapeShellArg config.my.font} \
      > $out/share/sddm/themes/hyprlock/theme.conf
  '';
in
{
  programs.hyprland.enable = true;

  security.pam.services.hyprlock = { };

  environment.systemPackages = [ sddmTheme ];

  services.xserver.xkb = {
    layout = "us,br";
    variant = ",abnt2";
    options = "grp:alt_shift_toggle";
  };

  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
      theme = "hyprlock";
    };

    defaultSession = "hyprland";
  };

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
        config.my.font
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

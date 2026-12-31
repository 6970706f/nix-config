{
  config,
  lib,
  pkgs,
  ...
}:

let
  # the greeter runs as the sddm user and can't read the theme manager's state file (it's in
  # the user's home), so it takes the palette of the mode the user's session starts in
  theme = config.home-manager.users.${config.my.user}.my.theme;
  palette = theme.palettes.${theme.defaultMode};

  sddmTheme = pkgs.runCommand "sddm-theme-hyprlock" { } ''
    mkdir -p $out/share/sddm/themes
    cp -r ${./sddm-theme} $out/share/sddm/themes/hyprlock
    chmod u+w $out/share/sddm/themes/hyprlock
    cp ${themeConf} $out/share/sddm/themes/hyprlock/theme.conf
  '';

  # quoted: QSettings would otherwise be free to read "#…" as a comment
  themeConf = pkgs.writeText "theme.conf" (
    lib.generators.toINI { mkKeyValue = k: v: ''${k}="${v}"''; } {
      General = {
        inherit (config.my) user font;
        inherit (palette) background foreground;
      };
    }
  );

  mode = m: "${toString m.width}x${toString m.height}@${toString m.refresh}";

  # nixpkgs' weston.ini for SDDM, plus an [output] per monitor: without one weston lights
  # each output at its EDID-preferred mode (60 Hz on the ultrawide), and Hyprland then has
  # to modeset again after login. Same mode everywhere → no blank screen in between.
  # max-bpc too: weston defaults to 16 (the link runs at 10 bpc), Hyprland's aquamarine
  # sets 8 for its 8-bit buffers, and amdgpu does a full modeset when that changes.
  westonIni = pkgs.writeText "weston.ini" (
    lib.generators.toINI { } {
      libinput = {
        enable-tap = config.services.libinput.mouse.tapping;
        left-handed = config.services.libinput.mouse.leftHanded;
      };
      keyboard = with config.services.xserver.xkb; {
        keymap_model = model;
        keymap_layout = layout;
        keymap_variant = variant;
        keymap_options = options;
      };
    }
    + lib.concatMapStrings (m: ''

      [output]
      name=${m.output}
      mode=${mode m}
      max-bpc=8
    '') config.my.monitors
  );
in
{
  programs.hyprland.enable = true;

  # quickshell's lock screen (PamContext { config: "quickshell" }); hyprlock is the fallback
  # for when quickshell isn't running
  security.pam.services.quickshell = { };
  security.pam.services.hyprlock = { };

  # the kernel console too, so boot → SDDM doesn't switch modes either
  boot.kernelParams = map (m: "video=${m.output}:${mode m}") config.my.monitors;

  environment.systemPackages = [ sddmTheme ];

  services.xserver.xkb = {
    layout = "us,br";
    variant = ",abnt2";
    options = "grp:alt_shift_toggle";
  };

  environment.sessionVariables.GVFS_DISABLE_FUSE = "1";

  services.displayManager = {
    sddm = {
      enable = true;
      wayland = {
        enable = true;
        compositorCommand = "${lib.getExe pkgs.weston} --shell=kiosk -c ${westonIni}";
      };
      theme = "hyprlock";
    };

    defaultSession = "hyprland";
  };

  fonts.packages = with pkgs; [
    inter
    jetbrains-mono
    lexend
    material-symbols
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

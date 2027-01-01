# qs-test: runs a host's built quickshell config in a throwaway headless sway, cut off from
# the live session (private session bus, no system bus, temp HOME/XDG dirs, stand-ins for what
# would reach the machine: see fakes/).
#   nix run .#qs-test-desktop -- verify [PART…]    load, call every IPC target and check what they do,
#                                                    fail on QML errors (all parts by default)
#   nix run .#qs-test-desktop -- shoot DIR [MODE…]   screenshot every scene (default modes: dark light)
#   nix run .#qs-test-desktop -- compare A B         pixel-compare two shoot directories
# QS_TEST_KEEP=1 keeps the sandbox directory; QS_TEST_NOMASK=1 shoots without the masks;
# QS_TEST_SCENES=REGEX shoots only the matching scenes. Each run has a sandbox of its own, so
# two modes can be shot at the same time.
# --config DIR (before the command) runs another build, e.g. an older revision's config.
{
  pkgs,
  lib,
  host,
}:

let
  hm = host.config.home-manager.users.${host.config.my.user};
  quickshell = hm.programs.quickshell.package;

  fonts = pkgs.makeFontsConf { fontDirectories = host.config.fonts.packages; };

  # a few launcher entries, so the app list isn't empty and doesn't depend on what's installed
  applications = pkgs.runCommand "qs-test-applications" { } ''
    mkdir -p $out/share/applications
    for app in Calculator Files Terminal "Text Editor" "Web Browser"; do
      icon=$(echo "$app" | tr 'A-Z ' 'a-z-')
      printf '[Desktop Entry]\nType=Application\nName=%s\nExec=started %s\nIcon=%s\n' \
        "$app" "$icon" "$icon" > "$out/share/applications/$icon.desktop"
    done
  '';

  # a mouse that stays connected; wtype does the keyboard
  pointer =
    pkgs.runCommandCC "qs-test-pointer"
      {
        nativeBuildInputs = [ pkgs.wayland-scanner ];
        buildInputs = [ pkgs.wayland ];
      }
      ''
        protocol=${pkgs.wlr-protocols}/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
        wayland-scanner client-header $protocol wlr-virtual-pointer-unstable-v1-client-protocol.h
        wayland-scanner private-code $protocol protocol.c
        mkdir -p $out/bin
        $CC -Wall -Wextra -Werror -I. -o $out/bin/qs-test-pointer ${./pointer.c} protocol.c -lwayland-client
      '';

  # a media player to control over MPRIS
  player = pkgs.writers.writePython3Bin "qs-test-player" {
    libraries = [ pkgs.python3Packages.dbus-fast ];
    # D-Bus signatures in annotations, which flake8 reads as Python
    flakeIgnore = [
      "E501"
      "F722"
      "F821"
    ];
  } (builtins.readFile ./player.py);

  # each one keeps its state in $QS_FAKE_STATE instead of touching the machine
  fake =
    name: file:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = with pkgs; [
        coreutils
        gawk
        gnugrep
        gnused
      ];
      bashOptions = [ "pipefail" ];
      text = builtins.readFile file;
    };
  fakes = pkgs.symlinkJoin {
    name = "qs-test-fakes";
    paths = [
      (fake "awww" ./fakes/awww.sh)
      (fake "hyprctl" ./fakes/hyprctl.sh)
      (fake "loginctl" ./fakes/systemctl.sh)
      (fake "nmcli" ./fakes/nmcli.sh)
      (fake "systemctl" ./fakes/systemctl.sh)
      (fake "systemd-run" ./fakes/systemd-run.sh)
      (fake "xdg-open" ./fakes/systemctl.sh)
      (fake "started" ./fakes/systemctl.sh) # what the test applications run
    ]
    # nothing opened from the launcher starts for real
    ++ map (app: fake app ./fakes/systemctl.sh) (lib.unique (lib.attrValues host.config.my.apps));
  };
in
pkgs.writeShellApplication {
  name = "qs-test";
  runtimeInputs = with pkgs; [
    coreutils
    dbus
    diffutils
    findutils
    gawk
    gnugrep
    gnused
    grim
    imagemagick
    libnotify
    player
    pointer
    procps
    quickshell
    sway
    wl-clipboard
    wtype
    host.config.services.pipewire.package
    host.config.services.pipewire.wireplumber.package
  ];
  runtimeEnv = {
    QS_TEST_AUDIO = ./audio;
    QS_TEST_EDITOR = host.config.my.apps.editor;
    QS_TEST_FAKES = fakes;
    QS_TEST_FILE_MANAGER = host.config.my.apps.fileManager;
    QS_TEST_CONFIG = hm.xdg.configFile."quickshell".source;
    QS_TEST_FONTS = fonts;
    QS_TEST_DATA = lib.makeSearchPath "share" [
      applications
      hm.gtk.iconTheme.package
      pkgs.hicolor-icon-theme
    ];
    QS_TEST_ICON_THEME = hm.gtk.iconTheme.name;
    QS_TEST_PAM = "${pkgs.linux-pam}/lib/security";
  };
  text = builtins.readFile ./qs-test.sh;
}

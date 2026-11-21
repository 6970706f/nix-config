{ pkgs, inputs, ... }:

let
  packetTracerPtBr = pkgs.cisco-packet-tracer_9.override {
    appimageTools = pkgs.appimageTools // {
      wrapType2 =
        args:
        pkgs.appimageTools.wrapAppImage (
          args
          // {
            src = pkgs.appimageTools.extract {
              inherit (args) pname version src;
              postExtract = ''
                chmod u+w $out/opt/pt/languages
                cp ${../assets/packet-tracer/Portuguese_BR.ptl} $out/opt/pt/languages/Portuguese_BR.ptl
                chmod u+w $out/opt/pt
                ln -s languages $out/opt/pt/LANGUAGES
              '';
            };
          }
        );
    };
  };
in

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
    packetTracerPtBr
  ];
}

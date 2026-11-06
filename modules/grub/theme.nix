{
  stdenvNoCC,
  grub2,
  imagemagick,
  nerd-fonts,
  height ? 1080,
  title ? "nixos",
  subtitle ? "select an entry",
}:

stdenvNoCC.mkDerivation {
  name = "grub-theme-mono-${toString height}";

  dontUnpack = true;

  nativeBuildInputs = [
    grub2
    imagemagick
  ];

  env = {
    TITLE = title;
    SUBTITLE = subtitle;
    FONT_TEXT = "${nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFont-ExtraLight.ttf";
    FONT_ICONS = "${nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf";
  };

  installPhase = ''
    runHook preInstall
    HOME=$TMPDIR bash ${./build.sh} ${toString height} $out
    runHook postInstall
  '';
}

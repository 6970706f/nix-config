{ osConfig, ... }:

{
  programs.kitty = {
    enable = true;

    settings = {
      confirm_os_window_close = 0;
      font_family = ''family="${osConfig.my.font}" style="ExtraLight"'';
    };
  };
}

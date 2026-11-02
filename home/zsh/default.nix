{ ... }:

{
  programs.zsh = {
    enable = true;

    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      rebuild = "nixos-rebuild switch --sudo --flake /etc/nixos#nixos";
      update-nixblend = "nix flake update nixblend --flake /etc/nixos";
    };

    history = {
      size = 10000;
      ignoreAllDups = true;
      ignorePatterns = [
        "rm *"
        "pkill *"
        "cp *"
        "poweroff"
        "reboot"
      ];
    };

    oh-my-zsh = {
      enable = true;
      theme = "kardan";

      plugins = [
        "git"
        "sudo"
        "z"
        "extract"
        "colored-man-pages"
      ];
    };
  };
}

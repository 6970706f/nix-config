{
  programs.zsh = {
    enable = true;

    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      rebuild = "nixos-rebuild switch --sudo --flake /etc/nixos";
      update = "nix flake update --flake /etc/nixos && sudo nixos-rebuild switch --flake /etc/nixos";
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

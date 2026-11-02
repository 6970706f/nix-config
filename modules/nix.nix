{ inputs, ... }:

{
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # Builds yield to the desktop, so more cores are safe to give them.
  nix.daemonCPUSchedPolicy = "batch";
  nix.daemonIOSchedClass = "idle";

  nix.settings = {
    max-jobs = 3;
    cores = 4;
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };

  # Everything comes from the flake.
  nix.channel.enable = false;

  nixpkgs.config.allowUnfree = true;
  # Home Manager shares these pkgs (useGlobalPkgs), so the overlay must be set here.
  nixpkgs.overlays = [
    (final: _prev: {
      unstable = import inputs.nixpkgs-unstable {
        inherit (final.stdenv.hostPlatform) system;
        config.allowUnfree = true;
      };
    })
  ];

  documentation.nixos.enable = false;
}

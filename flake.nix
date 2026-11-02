{
  description = "NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    spotifast = {
      url = "github:crmne/spotifast/v0.14.2";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixblend = {
      url = "github:6970706f/nix_blend";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      username = "user";
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      formatter.${system} = pkgs.nixfmt;

      checks.${system}.lint =
        pkgs.runCommand "lint"
          {
            nativeBuildInputs = with pkgs; [
              deadnix
              nixfmt
              shellcheck
            ];
          }
          ''
            cd ${./.}
            find . -name "*.nix" ! -name hardware-configuration.nix -exec nixfmt --check {} +
            deadnix --fail --exclude hardware-configuration.nix .
            shellcheck home/hyprland/config/scripts/*.sh home/matugen/config/gtk-wallpaper-colors
            touch $out
          '';

      templates = {
        rust = {
          path = ./templates/rust;
          description = "Rust development shell";
        };
        c = {
          path = ./templates/c;
          description = "C development shell";
        };
        esp32 = {
          path = ./templates/esp32;
          description = "ESP32 development shell with ESP-IDF";
        };
      };

      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs username;
        };

        modules = [
          ./configuration.nix

          inputs.home-manager.nixosModules.home-manager

          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;

              extraSpecialArgs = {
                inherit inputs;
              };

              backupFileExtension = "hm-backup";

              users.${username} = ./home;
            };
          }
        ];
      };
    };
}

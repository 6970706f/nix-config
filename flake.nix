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

    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;

      username = "user";
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      formatter = pkgs.nixfmt-tree.override {
        settings.formatter.nixfmt.excludes = [ "hosts/*/hardware-configuration.nix" ];
      };

      hyprlandCheck =
        hostname: host:
        let
          hyprFiles = lib.filterAttrs (
            name: _: lib.hasPrefix "hypr/" name
          ) host.config.home-manager.users.${username}.xdg.configFile;
        in
        pkgs.runCommand "hyprland-${hostname}" { } ''
          export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
          ${lib.concatMapAttrsStringSep "\n" (name: file: ''
            mkdir -p "$(dirname ${name})"
            cp -rLT --no-preserve=mode ${file.source} ${name}
          '') hyprFiles}
          ${lib.getExe' host.config.programs.hyprland.package "Hyprland"} --verify-config -c hypr/hyprland.lua
          touch $out
        '';

      mkHost =
        hostname:
        nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs username;
          };

          modules = [
            ./hosts/${hostname}

            { networking.hostName = hostname; }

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
    in
    {
      formatter.${system} = formatter;

      checks.${system} = {
        format = pkgs.runCommand "format" { } ''
          cp -r --no-preserve=mode ${./.} src
          ${lib.getExe formatter} --ci --tree-root src
          touch $out
        '';

        deadnix = pkgs.runCommand "deadnix" { nativeBuildInputs = [ pkgs.deadnix ]; } ''
          cd ${./.}
          deadnix --fail --exclude hosts/*/hardware-configuration.nix -- .
          touch $out
        '';

        shellcheck = pkgs.runCommand "shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
          cd ${./.}
          shellcheck home/hyprland/config/scripts/*.sh home/matugen/config/gtk-wallpaper-colors
          shellcheck --shell=bash home/quickshell/scripts/*.sh
          touch $out
        '';
      }
      // lib.mapAttrs' (
        hostname: host: lib.nameValuePair "hyprland-${hostname}" (hyprlandCheck hostname host)
      ) self.nixosConfigurations;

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

      nixosConfigurations = nixpkgs.lib.genAttrs [
        "desktop"
        "laptop"
      ] mkHost;
    };
}

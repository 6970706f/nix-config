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
          ) host.config.home-manager.users.${host.config.my.user}.xdg.configFile;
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
            inherit inputs;
          };

          modules = [
            ./hosts/${hostname}

            { networking.hostName = hostname; }

            inputs.home-manager.nixosModules.home-manager

            (
              { config, ... }:
              {
                home-manager = {
                  useGlobalPkgs = true;
                  useUserPackages = true;

                  extraSpecialArgs = {
                    inherit inputs;
                  };

                  backupFileExtension = "hm-backup";

                  users.${config.my.user} = ./home;
                };
              }
            )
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

        # fails on QML syntax errors only; qmllint can't resolve the qs.* imports,
        # so those (and what depends on them) stay warnings
        qml = pkgs.runCommand "qmllint" { nativeBuildInputs = [ pkgs.qt6.qtdeclarative ]; } ''
          cd ${./home/quickshell/config}
          if ! qmllint -I ${pkgs.quickshell}/lib/qt-6/qml $(find . -name '*.qml') > $TMPDIR/lint.log 2>&1; then
            grep -A3 '^Error' $TMPDIR/lint.log
            exit 1
          fi
          touch $out
        '';
      };

      # heavier validation, built on demand instead of by every `nix flake check`:
      #   nix build .#build-desktop            the whole system; also shellchecks every script
      #   nix build .#verify-hyprland-desktop  Hyprland --verify-config on the generated config
      #   nix run .#qs-test-desktop -- verify  load the quickshell config headless (home/quickshell/tests)
      packages.${system} = lib.concatMapAttrs (hostname: host: {
        "build-${hostname}" = host.config.system.build.toplevel;
        "verify-hyprland-${hostname}" = hyprlandCheck hostname host;
        "qs-test-${hostname}" = import ./home/quickshell/tests { inherit pkgs lib host; };
      }) self.nixosConfigurations;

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

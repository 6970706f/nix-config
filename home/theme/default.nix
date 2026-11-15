{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;

  cfg = config.my.theme;
  modes = [
    "dark"
    "light"
  ];

  # one "<name>\t<timeout>\t<command>" line per adapter, read by theme-core
  registry = pkgs.writeText "theme-adapters.tsv" (
    lib.concatMapAttrsStringSep "" (
      name: adapter: "${name}\t${toString adapter.timeout}\t${lib.getExe adapter.package}\n"
    ) cfg.adapters
  );

  core = pkgs.writeShellApplication {
    name = "theme-core";
    runtimeInputs = with pkgs; [
      coreutils
      gnused
      util-linux
    ];
    # failures are handled one by one, so an adapter failing doesn't abort the run
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    runtimeEnv = {
      THEME_STATE_DIR = dirOf cfg.stateFile;
      THEME_DEFAULT = cfg.defaultMode;
      THEME_PALETTES = builtins.path {
        path = ./themes;
        name = "theme-palettes";
      };
      THEME_ADAPTERS = registry;
    };
    text = builtins.readFile ./core/theme-core.sh;
  };

  themectl = pkgs.writeShellApplication {
    name = "themectl";
    runtimeInputs = [ core ];
    bashOptions = [
      "nounset"
      "pipefail"
    ];
    text = builtins.readFile ./cli/themectl.sh;
  };

  adapter = types.submodule {
    options = {
      package = mkOption {
        type = types.package;
        description = "Package whose main program applies a mode; see the contract in README.md.";
      };
      timeout = mkOption {
        type = types.ints.positive;
        default = 15;
        description = "Seconds before theme-core gives up on the adapter and reports it as failed.";
      };
    };
  };
in
{
  imports = [ ./adapters ];

  options.my.theme = {
    defaultMode = mkOption {
      type = types.enum modes;
      default = "dark";
      description = "Mode in effect until one is chosen (while there is no state file).";
    };

    adapters = mkOption {
      type = types.attrsOf adapter;
      default = { };
      description = "Apps that follow the global mode, keyed by a lowercase name.";
    };

    # read-only: what front ends and consumers (quickshell) are given
    stateFile = mkOption {
      type = types.str;
      readOnly = true;
      default = "${config.xdg.stateHome}/theme-manager/current";
      description = "File holding the current mode; only theme-core writes it.";
    };

    core = mkOption {
      type = types.package;
      readOnly = true;
      default = core;
      description = "theme-core, the controller that front ends call to change the mode.";
    };

    palettes = mkOption {
      type = types.attrsOf (types.attrsOf types.str);
      readOnly = true;
      default = lib.genAttrs modes (mode: lib.importJSON ./themes/${mode}.json);
      description = "Colors of each mode, from themes/<mode>.json.";
    };
  };

  config = {
    assertions = [
      {
        assertion = lib.all (name: builtins.match "[a-z0-9-]+" name != null) (lib.attrNames cfg.adapters);
        message = "my.theme.adapters: names must be lowercase letters, digits and dashes.";
      }
    ];

    home.packages = [ themectl ];

    # a rebuild can rewrite app configs; this brings every app back to the global mode
    # (and creates the state file on first use). App modules that regenerate a config the
    # adapters edit run their activation before this one.
    home.activation.themeManager = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${lib.getExe core} apply > /dev/null \
        || warnEcho "theme manager: some adapters failed, see ${dirOf cfg.stateFile}/log"
    '';
  };
}

{self}: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.matus-shell;
  system = pkgs.stdenv.hostPlatform.system;

  defaultFonts = [
    self.packages.${system}.fonts
    pkgs.material-symbols
    pkgs.nerd-fonts.jetbrains-mono
    pkgs.noto-fonts-color-emoji
  ];

  defaultThemes = [
    pkgs.papirus-icon-theme
    pkgs.bibata-cursors
  ];

  dotsLib = import ./dots.nix;
  dotsPkgMap = dotsLib.packagesFor pkgs;
  selectedDotsComponents = lib.unique (
    lib.optionals cfg.dots.enable dotsLib.defaultComponents
    ++ cfg.dots.components
  );
  dotfilePackages = lib.concatMap (id: dotsPkgMap.${id}) selectedDotsComponents;
in {
  options.programs.matus-shell = {
    enable = lib.mkEnableOption "Matushell desktop shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${system}.default;
      defaultText = lib.literalExpression "inputs.matus-shell.packages.\${system}.default";
      description = "The matus-shell package to install.";
    };

    fonts.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install bundled fonts along with Material Symbols, JetBrains Mono Nerd Font, and Noto Color Emoji.";
    };

    themes.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install optional icon and cursor themes (Papirus and Bibata).";
    };

    dots = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Install packages for all default dotfile components defined in dots/manifest.toml.";
      };

      components = lib.mkOption {
        type = lib.types.listOf (lib.types.enum dotsLib.componentIds);
        default = [];
        description = "Install packages for specific dotfile components matching dots/manifest.toml component IDs.";
      };
    };

    systemd.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable a systemd user service running `matus run` bound to hyprland-session.target.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
      description = "Extra packages to install alongside matus-shell (e.g., skwd-deck-steamworks or optional theming tools).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.unique (
      [cfg.package]
      ++ lib.optionals cfg.fonts.enable defaultFonts
      ++ lib.optionals cfg.themes.enable defaultThemes
      ++ dotfilePackages
      ++ cfg.extraPackages
    );

    fonts.fontconfig.enable = lib.mkIf cfg.fonts.enable (lib.mkDefault true);

    systemd.user.services.matus-shell = lib.mkIf cfg.systemd.enable {
      Unit = {
        Description = "Matushell Quickshell desktop shell";
        PartOf = ["hyprland-session.target"];
        After = ["hyprland-session.target"];
      };

      Service = {
        ExecStart = "${cfg.package}/bin/matus run";
        Restart = "on-failure";
        RestartSec = 2;
      };

      Install = {
        WantedBy = ["hyprland-session.target"];
      };
    };
  };
}

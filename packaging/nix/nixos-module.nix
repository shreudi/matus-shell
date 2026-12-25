{self}: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.matus-shell;
  system = pkgs.stdenv.hostPlatform.system;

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
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.unique (
      [cfg.package]
      ++ dotfilePackages
    );

    fonts.packages = lib.mkIf cfg.fonts.enable [
      self.packages.${system}.fonts
      pkgs.material-symbols
      pkgs.nerd-fonts.jetbrains-mono
      pkgs.noto-fonts-color-emoji
    ];
  };
}

{self}: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.matus-shell;
  system = pkgs.stdenv.hostPlatform.system;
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
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [cfg.package];

    fonts.packages = lib.mkIf cfg.fonts.enable [
      self.packages.${system}.fonts
      pkgs.material-symbols
      pkgs.nerd-fonts.jetbrains-mono
      pkgs.noto-fonts-color-emoji
    ];
  };
}

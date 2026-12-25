# Shared dotfile component metadata and nixpkgs package mapping.
# Matches component IDs in dots/manifest.toml.
rec {
  componentIds = [
    "hypr"
    "matugen"
    "fontconfig"
    "kitty"
    "foot"
    "fish"
    "yazi"
    "thunar"
  ];

  # Components with `default = true` in dots/manifest.toml.
  defaultComponents = componentIds;

  packagesFor = pkgs: {
    # Hyprland is already a core dependency / system compositor.
    hypr = [];

    # matugen is bundled in package.nix; darkly-bin, qtengine, and
    # python-materialyoucolor are AUR-only / not in nixpkgs.
    matugen = [
      pkgs.adw-gtk3
      pkgs.papirus-folders
    ];

    # Fontconfig is already handled by fonts/core.
    fontconfig = [];

    kitty = [
      pkgs.kitty
    ];

    foot = [
      pkgs.foot
    ];

    fish = [
      pkgs.fish
      pkgs.fastfetch
      pkgs.eza
      pkgs.fzf
      pkgs.zoxide
      pkgs.lazygit
      pkgs.figlet
    ];

    yazi = [
      pkgs.yazi
    ];

    thunar = [
      pkgs.xfce.thunar
    ];
  };
}

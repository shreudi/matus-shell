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
    hypr = [
      pkgs.foot
      pkgs.fish
      pkgs.thunar
      pkgs.btop
    ];

    # matugen (python3 + materialyoucolor) is bundled in package.nix.
    # For live gsettings updates on minimal NixOS (without GNOME), also enable
    # programs.dconf.enable = true in your host config.
    matugen = [
      pkgs.adw-gtk3
      pkgs.papirus-folders
      pkgs.darkly
      pkgs.qtengine
      pkgs.glib
      pkgs.gsettings-desktop-schemas
    ];

    # Fontconfig is already handled by fonts/core.
    fontconfig = [];

    kitty = [
      pkgs.kitty
      pkgs.fish
    ];

    foot = [
      pkgs.foot
      pkgs.fish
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
      pkgs.thunar
    ];
  };
}

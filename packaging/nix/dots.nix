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

  # Shared matugen wrapper with python3 + materialyoucolor so post_hook scripts
  # (e.g. generate-term-colors.py) work both inside `matus` and in user shells.
  mkMatugenWrapped = {
    lib,
    symlinkJoin,
    makeWrapper,
    matugen,
    python3,
  }: let
    matugenPython = python3.withPackages (ps: [
      ps.materialyoucolor
    ]);
  in
    symlinkJoin {
      name = "matugen-wrapped-${matugen.version or "unstable"}";
      paths = [matugen];
      nativeBuildInputs = [makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/matugen \
          --prefix PATH : "${lib.makeBinPath [matugenPython]}"
      '';
    };

  packagesFor = pkgs: let
    matugenWrapped = mkMatugenWrapped {
      inherit (pkgs) lib symlinkJoin makeWrapper matugen python3;
    };
  in {
    hypr = [
      pkgs.foot
      pkgs.fish
      pkgs.thunar
      pkgs.btop
    ];

    # For live gsettings updates on
    # minimal NixOS (without GNOME), also enable programs.dconf.enable = true.
    matugen = [
      matugenWrapped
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

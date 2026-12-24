{
  description = "Material 3 Expressive Quickshell desktop shell for Hyprland";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    quickshell = {
      url = "git+https://git.outfoxxed.me/outfoxxed/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    m3shapes = {
      url = "github:soramanew/m3shapes/32ad9ce328bb77ed349b40a3be10ee9ea610b8ab";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Note: github:liixini/skwd-deck and github:liixini/skwd-paper are Rust
    # workspaces without an upstream flake.nix (and require private FFmpeg /
    # model assets). Provide them via programs.matus-shell.extraPackages or
    # system packages if you use wallpaper delegation.
  };

  outputs = {
    self,
    nixpkgs,
    quickshell,
    m3shapes,
  }: let
    systems = [
      "x86_64-linux"
      "aarch64-linux"
    ];

    forEachSystem = nixpkgs.lib.genAttrs systems;

    mkPkgsFor = system:
      nixpkgs.legacyPackages.${system};

    mkM3Shapes = system:
      m3shapes.packages.${system}.default;

    mkQuickshellWrapped = system: let
      pkgs = mkPkgsFor system;
      m3shapesPkg = mkM3Shapes system;
      qsPkg = quickshell.packages.${system}.default;
      qmlImportPath = pkgs.lib.makeSearchPath "lib/qt-6/qml" [
        m3shapesPkg
        pkgs.qt6.qtmultimedia
      ];
    in
      pkgs.symlinkJoin {
        name = "quickshell-wrapped-${qsPkg.version or "unstable"}";
        paths = [qsPkg];
        nativeBuildInputs = [pkgs.makeWrapper];
        postBuild = ''
          wrapProgram $out/bin/quickshell \
            --prefix QML_IMPORT_PATH : "${qmlImportPath}" \
            --prefix QML2_IMPORT_PATH : "${qmlImportPath}"
        '';
        meta = qsPkg.meta or {
          description = "Quickshell wrapped with m3shapes and qtmultimedia QML modules";
          platforms = systems;
        };
      };

    mkFonts = system: let
      pkgs = mkPkgsFor system;
    in
      pkgs.callPackage ./packaging/nix/fonts.nix {
        src = ./.;
      };
  in {
    packages = forEachSystem (system: let
      pkgs = mkPkgsFor system;
      m3shapesPkg = mkM3Shapes system;
      quickshellWrapped = mkQuickshellWrapped system;
      fontsPkg = mkFonts system;
      matusShellPkg = pkgs.callPackage ./packaging/nix/package.nix {
        src = ./.;
        version = self.shortRev or self.dirtyShortRev or "unstable";
        quickshell-wrapped = quickshellWrapped;
        m3shapes = m3shapesPkg;
      };
    in {
      default = matusShellPkg;
      matus-shell = matusShellPkg;
      fonts = fontsPkg;
      quickshell-wrapped = quickshellWrapped;
      m3shapes = m3shapesPkg;
    });

    devShells = forEachSystem (system: let
      pkgs = mkPkgsFor system;
    in {
      default = pkgs.callPackage ./packaging/nix/devshell.nix {
        quickshell-wrapped = self.packages.${system}.quickshell-wrapped;
        m3shapes = self.packages.${system}.m3shapes;
        matus-fonts = self.packages.${system}.fonts;
      };
    });

    homeManagerModules = {
      default = import ./packaging/nix/hm-module.nix {inherit self;};
      matus-shell = import ./packaging/nix/hm-module.nix {inherit self;};
    };

    nixosModules = {
      default = import ./packaging/nix/nixos-module.nix {inherit self;};
      matus-shell = import ./packaging/nix/nixos-module.nix {inherit self;};
    };
  };
}

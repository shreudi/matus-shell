{
  description = "Material 3 Expressive Quickshell desktop shell for Hyprland";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    quickshell = {
      url = "git+https://git.outfoxxed.me/quickshell/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    m3shapes = {
      url = "github:soramanew/m3shapes/32ad9ce328bb77ed349b40a3be10ee9ea610b8ab";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    skwd-wall.url = "github:liixini/skwd-wall";
  };

  outputs = {
    self,
    nixpkgs,
    quickshell,
    m3shapes,
    skwd-wall,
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
      qsPkg = quickshell.packages.${system}.default;
      fontsPkg = mkFonts system;
      skwdPkgs = skwd-wall.packages.${system};
      matusShellPkg = pkgs.callPackage ./packaging/nix/package.nix {
        src = ./.;
        version = self.shortRev or self.dirtyShortRev or "unstable";
        commit = self.rev or self.dirtyRev or "";
        quickshell = qsPkg;
        m3shapes = m3shapesPkg;
        skwd-deck = skwdPkgs.skwd-deck;
        skwd-paper = skwdPkgs.skwd-paper;
      };
    in {
      default = matusShellPkg;
      matus-shell = matusShellPkg;
      fonts = fontsPkg;
      m3shapes = m3shapesPkg;
    });

    devShells = forEachSystem (system: let
      pkgs = mkPkgsFor system;
    in {
      default = pkgs.callPackage ./packaging/nix/devshell.nix {
        quickshell = quickshell.packages.${system}.default;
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

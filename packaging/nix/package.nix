{
  lib,
  buildGoModule,
  makeWrapper,
  symlinkJoin,
  qt6,
  quickshell-wrapped,
  m3shapes,
  skwd-deck,
  skwd-paper,
  hyprland,
  networkmanager,
  matugen,
  python3,
  wl-clipboard,
  libnotify,
  jq,
  git,
  xdg-utils,
  fontconfig,
  cava,
  cliphist,
  wl-clip-persist,
  gpu-screen-recorder,
  linuxPackages,
  slurp,
  swappy,
  hyprsunset,
  brightnessctl,
  ddcutil,
  ffmpeg,
  libqalculate,
  yad,
  trash-cli,
  pciutils,
  src ? ../..,
  version ? "unstable",
  commit ? "",
  withFeatures ? true,
}: let
  qmlPaths = lib.makeSearchPath "lib/qt-6/qml" [
    m3shapes
    qt6.qtmultimedia
  ];

  matugenPython = python3.withPackages (ps: [
    ps.materialyoucolor
  ]);

  # Wrap matugen so its post_hook scripts (e.g. generate-term-colors.py) can
  # import materialyoucolor without putting a conflicting python3 in the user's profile.
  matugenWrapped = symlinkJoin {
    name = "matugen-wrapped-${matugen.version or "unstable"}";
    paths = [matugen];
    nativeBuildInputs = [makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/matugen \
        --prefix PATH : "${lib.makeBinPath [matugenPython]}"
    '';
  };

  coreRuntimeDeps = [
    quickshell-wrapped
    hyprland
    networkmanager
    matugenWrapped
    wl-clipboard
    libnotify
    jq
    git
    xdg-utils
    fontconfig
    skwd-deck
    skwd-paper
  ];

  # Optional feature CLI dependencies.
  # Following caelestia-shell/cli: compositor & CLI tools (hyprland,
  # networkmanager, gpu-screen-recorder, cpupower) are bundled in runtimeDeps,
  # while OS-level D-Bus/systemd services (pipewire, bluez, polkit,
  # gnome-keyring, xdg-desktop-portal-*) are left to the host NixOS config.
  featureRuntimeDeps = [
    cava
    cliphist
    wl-clip-persist
    gpu-screen-recorder
    linuxPackages.cpupower
    slurp
    swappy
    hyprsunset
    brightnessctl
    ddcutil
    ffmpeg
    libqalculate
    yad
    trash-cli
    pciutils
  ];

  runtimeDeps = coreRuntimeDeps ++ lib.optionals withFeatures featureRuntimeDeps;
  runtimePath = lib.makeBinPath runtimeDeps;
in
  buildGoModule {
    pname = "matus-shell";
    inherit version src;

    modRoot = "backend";
    subPackages = ["cmd/matus"];

    vendorHash = "sha256-q5/CYZ7Lai7fd7/YyK2MfOiYKVsUPvZUiN8IP66CCSg=";

    env.CGO_ENABLED = "0";
    ldflags = [
      "-s"
      "-w"
      "-X main.version=${version}"
      "-X main.installMethod=nix"
      "-X main.commit=${commit}"
    ];

    nativeBuildInputs = [
      makeWrapper
    ];

    postInstall = ''
      mkdir -p "$out/share/quickshell/matus"
      cp -a "$src/quickshell/." "$out/share/quickshell/matus/"
      chmod -R u+w "$out/share/quickshell/matus"
      rm -f \
        "$out/share/quickshell/matus/.gitignore" \
        "$out/share/quickshell/matus/.qmllint.ini" \
        "$out/share/quickshell/matus/.qmlls.ini"

      mkdir -p "$out/share/quickshell/matus/Shaders/qsb"
      for frag in "$out/share/quickshell/matus/Shaders/frag"/*.frag; do
        [ -f "$frag" ] || continue
        base="$(basename "$frag" .frag)"
        echo "Compiling $base.frag -> $base.frag.qsb"
        ${lib.getExe' qt6.qtshadertools "qsb"} --glsl "100 es,120,150" --hlsl 100 --msl 12 \
          -o "$out/share/quickshell/matus/Shaders/qsb/$base.frag.qsb" "$frag"
      done

      wrapProgram "$out/bin/matus" \
        --set-default MATUS_SHELL_DIR "$out/share/quickshell/matus" \
        --prefix QML_IMPORT_PATH : "${qmlPaths}" \
        --prefix QML2_IMPORT_PATH : "${qmlPaths}" \
        --prefix PATH : "${runtimePath}"
    '';

    meta = {
      description = "Material 3 Expressive Quickshell desktop shell for Hyprland";
      homepage = "https://github.com/shreudi/matus-shell";
      license = lib.licenses.gpl3Plus;
      mainProgram = "matus";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    };
  }

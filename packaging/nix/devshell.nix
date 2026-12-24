{
  lib,
  mkShell,
  go,
  golangci-lint,
  nodejs,
  qt6,
  quickshell-wrapped,
  m3shapes,
  matus-fonts,
  material-symbols,
}: let
  qmlImportPath = lib.makeSearchPath "lib/qt-6/qml" [
    m3shapes
    qt6.qtmultimedia
  ];

  fontDataDirs = lib.makeSearchPath "share" [
    matus-fonts
    material-symbols
  ];
in
  mkShell {
    packages = [
      go
      golangci-lint
      nodejs
      qt6.qtbase
      qt6.qtdeclarative
      qt6.qtshadertools
      qt6.qtmultimedia
      quickshell-wrapped
      m3shapes
      matus-fonts
      material-symbols
    ];

    shellHook = ''
      export QML_IMPORT_PATH="${qmlImportPath}''${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
      export QML2_IMPORT_PATH="${qmlImportPath}''${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"
      export XDG_DATA_DIRS="${fontDataDirs}''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
    '';
  }

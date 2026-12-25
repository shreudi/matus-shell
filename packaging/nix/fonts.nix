{
  lib,
  stdenvNoCC,
  src ? ../..,
}:
stdenvNoCC.mkDerivation {
  pname = "matus-shell-fonts";
  version = "1.0.0";

  inherit src;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 quickshell/assets/fonts/GoogleSansFlex.ttf \
      "$out/share/fonts/truetype/matus/GoogleSansFlex.ttf"
    install -Dm644 quickshell/assets/fonts/TitanOne-Regular.ttf \
      "$out/share/fonts/truetype/matus/TitanOne-Regular.ttf"
    install -Dm644 quickshell/assets/fonts/LucidPoster.ttf \
      "$out/share/fonts/truetype/matus/LucidPoster.ttf"

    runHook postInstall
  '';

  meta = {
    description = "Bundled fonts for Matushell (Google Sans Flex, Titan One, Lucid Poster)";
    homepage = "https://github.com/shreudi/matus-shell";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}

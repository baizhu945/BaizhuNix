{ lib, pkgs, ... }:

let
  anthropic-mono-cjk-nf = pkgs.stdenvNoCC.mkDerivation {
    pname = "anthropic-mono-cjk-nf";
    version = "unstable-2026-12-09";

    src = pkgs.fetchgit {
      name = "AnthropicMono-Regular-CJK-NF-Extension";
      url = "https://github.com/Euphrosina/AnthropicMono-Regular-CJK-NF-Extension";
      rev = "e819f6cbc4477b7376b9b083a703efae0e0fcaa7";
      hash = "sha256-h2c2K8CbYKm9h69SSYSCF6YWCKo4U/ajjxWxVzZrb0M=";
      fetchSubmodules = false;
    };

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      install -Dm644 -t "$out/share/fonts/truetype" \
        AnthropicMono-Regular-CJK-NF.ttf \
        AnthropicMono-Regular-CJK-NF-Full.ttf \
        AnthropicMono-Regular-CJK-NF-Full-Lig.ttf \
        AnthropicMono-Regular-CJK-NF-Full-Lig-Soft.ttf
      install -Dm644 -t "$out/share/doc/anthropic-mono-cjk-nf" \
        FONT-NOTICES.md OFL-1.1-MAPLE.txt OFL-1.1-NOTO.txt

      runHook postInstall
    '';

    meta = {
      description = "Anthropic Mono with CJK glyphs and Nerd Font symbols";
      homepage = "https://github.com/Euphrosina/AnthropicMono-Regular-CJK-NF-Extension";
      platforms = lib.platforms.all;
    };
  };
in
{
  fonts.packages = [ anthropic-mono-cjk-nf ];
}

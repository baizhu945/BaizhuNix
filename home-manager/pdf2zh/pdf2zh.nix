{ pkgs, lib, ... }:

let
  # PDFMathTranslate 1.x and its BabelDOC backend require Python < 3.13.
  py = pkgs.python312;
  buildPython = pkgs.python3.withPackages (ps: [ ps.hatchling ]);
  installer = pkgs.python3Packages.installer; # Pure Python; also runs on 3.12.

  # As in latex-ocr.nix, use fixed-output wheels for native dependencies rather
  # than recompiling OpenCV, ONNX Runtime, MuPDF, and the Python stack.
  # The lock includes the ultrafast and OCR extras. It uses patched releases of
  # PyMuPDF/pdfminer-six and one headless OpenCV wheel for both BabelDOC and pdf2zh.
  wheels = pkgs.linkFarm "pdf2zh-wheels" (map ({ path, sha256 }: {
    name = baseNameOf path;
    path = pkgs.fetchurl {
      url = "https://files.pythonhosted.org/packages/${path}";
      inherit sha256;
    };
  }) (import ./pdf2zh-wheels.nix));

  pdf2zh = pkgs.stdenv.mkDerivation {
    pname = "pdf2zh";
    version = "1.9.12-unstable-2026-12-03";
    src = pkgs.fetchFromGitHub {
      owner = "PDFMathTranslate";
      repo = "PDFMathTranslate";
      rev = "e5a8aae3362731eea3387f2b57886e56434d618b";
      hash = "sha256-DsxIAtLPJiZm7UTUncVwMesJbW7nhk6uPKw0doxOBKA=";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.makeWrapper ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib pkgs.zlib ];
    dontConfigure = true;
    # Use the modern pdfminer.six graphics state without downgrading the parser.
    patches = [ ./pdfminer-graphic-state.patch ];
    postPatch = ''
      substituteInPlace pyproject.toml \
        --replace-fail 'pymupdf<1.25.3' 'pymupdf>=1.28.2,<2' \
        --replace-fail 'pdfminer-six==20250416' 'pdfminer-six>=20260107'
    '';

    buildPhase = ''
      runHook preBuild
      ${buildPython}/bin/python -m hatchling build -t wheel
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      prefix="$out/libexec/pdf2zh"
      installWheels() {
        PYTHONPATH=${installer}/${pkgs.python3.sitePackages} \
          ${py.interpreter} -m installer --prefix "$prefix" --no-compile-bytecode "$@"
      }
      runtimeWheels=()
      for file in ${wheels}/*.whl; do
        case "''${file##*/}" in
          tencentcloud_sdk_python_common-*) tencentCommon="$file" ;;
          *) runtimeWheels+=("$file") ;;
        esac
      done
      installWheels "''${runtimeWheels[@]}" dist/*.whl
      # Tencent's two split wheels both ship tencentcloud/__init__.py.
      installWheels --overwrite-existing "$tencentCommon"
      # Installed wheels have no Git checkout; use BabelDOC's version fallback
      # without printing Git's error every time the layout backend is imported.
      substituteInPlace "$prefix/${py.sitePackages}/babeldoc/const.py" \
        --replace-fail 'cwd=Path(__file__).resolve().parent,' \
          'cwd=Path(__file__).resolve().parent, stderr=subprocess.DEVNULL,'
      mkdir -p "$out/bin"
      makeWrapper "$prefix/bin/pdf2zh" "$out/bin/pdf2zh" \
        --set PYTHONPATH "$prefix/${py.sitePackages}" \
        --set PYTHONNOUSERSITE 1
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      export HOME="$TMPDIR"
      export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
      cd "$TMPDIR"
      export PYTHONPATH="$out/libexec/pdf2zh/${py.sitePackages}"
      ${py.interpreter} -c 'import pdf2zh.high_level, pdf2zh.doclayout, gradio_pdf, pdf_inspector'
      ${py.interpreter} ${./test-pdfminer-graphic-state.py}
      "$out/bin/pdf2zh" --version
      runHook postInstallCheck
    '';

    meta = {
      description = "Translate scientific PDFs while preserving equations and layout";
      homepage = "https://github.com/PDFMathTranslate/PDFMathTranslate";
      license = lib.licenses.agpl3Only;
      mainProgram = "pdf2zh";
      platforms = [ "x86_64-linux" ];
    };
  };
in
{
  home.packages = [ pdf2zh ];
}

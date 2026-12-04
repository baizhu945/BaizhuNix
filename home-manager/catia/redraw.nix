# 用 R20 自带的工具将默认宏库 XML 编译为原生参考设置。
# 只在 Nix 构建目录中运行，不导入用户的 CATSettings，不锁定宏选项。
{ pkgs, wine, catiaTree, macroLibrary }:
let
  settings = pkgs.replaceVars ./Scripting.xml {
    macroLibrary = pkgs.lib.escapeXML macroLibrary;
  };
in
pkgs.runCommandLocal "catia-v5r20-redraw-library" {
  nativeBuildInputs = [ wine ];
  FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ ]; };
} ''
  export HOME="$TMPDIR/home" WINEPREFIX="$TMPDIR/prefix" XDG_RUNTIME_DIR="$TMPDIR/runtime"
  export WINEDEBUG=-all WINEDLLOVERRIDES='mscoree,mshtml,winemenubuilder.exe='
  mkdir -m700 -p "$HOME" "$XDG_RUNTIME_DIR"
  wineboot -i

  c="$WINEPREFIX/drive_c"
  ln -s '${catiaTree}/win_b64' "$c/B20"
  mkdir -p "$c/Reference"
  cp ${settings} "$c/Scripting.xml"
  export CATDLLPath='C:\B20\code\bin' CATDictionaryPath='C:\B20\code\dictionary'
  export CATMsgCatalogPath='C:\B20\resources\msgcatalog' CATUserSettingPath='C:\Reference'
  wine 'C:\B20\code\bin\CATBatImpXMLSet.exe' 'C:\Scripting.xml'
  wineserver -w
  test -s "$c/Reference/Scripting.CATSettings"
  install -Dm444 "$c/Reference/Scripting.CATSettings" "$out/Reference/Scripting.CATSettings"
  install -Dm444 ${./RedrawViewport.CATScript} "$out/Macros/RedrawViewport.CATScript"
''

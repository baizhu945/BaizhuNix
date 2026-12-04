{
  nixpkgs.overlays = [
    (_final: prev: {
      wechat =
        let
          pkg = prev.wechat;
          source = pkg.passthru.source or { };
          brokenSnapshot = "https://web.archive.org/web/20261120133510id_/https://dldir1v6.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb";
        in
        if
          prev.stdenv.hostPlatform.system == "x86_64-linux" && (source.src.url or null) == brokenSnapshot
        then
          # This snapshot redirects to 4.1.13.26. The official 4.1.13.29 .deb matches nixpkgs' hash.
          pkg.overrideAttrs (_old: {
            src = prev.fetchurl {
              url = source.upstream.url;
              inherit (source.src) hash;
            };
          })
        else
          pkg;
    })
  ];
}

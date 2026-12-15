{ pkgs, ... }:

let
  wechat =
    if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      pkgs.wechat.overrideAttrs (_: {
        # Wayback 重定向到了旧版本；直接使用腾讯官网下载的 .deb。
        # 官网链接不含版本号，更新时需同时核对 version 和 hash。
        version = "4.1.13.29";
        src = pkgs.fetchurl {
          url = "https://dldir1v6.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb";
          hash = "sha256-1bIcbiEYaliywv1BcSpO+Q+UUnNZMaa4UA6FxbCROws=";
        };
      })
    else
      pkgs.wechat;
in
{
  home.packages = [ wechat ];
}

{ config, pkgs, lib, ... }:

let
  # Reproducible snapshot of the dsh PR branch plus its follow-up fixes.
  # Keep both rev and hash pinned; the source is the pushed fork revision,
  # not the local working tree.
  # dsh agent 通过 `dsh --profile headless --jsonl`(需 dsh.nix 的
  # headless-cc-connect.patch 支持 --session-id/--provider/--model/--reasoning-effort/--mode/--preset/--list-models/--jsonl)驱动:
  # /model、/mode 可用,confirm 模式的工具调用会以飞书审批卡片转发,
  # /preset 列出/切换空白会话的 dsh preset,/session 显示 dsh 会话标题。
  cc-connect = pkgs.buildGoModule rec {
    pname = "cc-connect";
    # version = "1.5.0-dsh-pr1682-fixes";
    version = "1.5.5";
    src = pkgs.lib.cleanSourceWith {
      src = pkgs.fetchFromGitHub {
        # owner = "<yourusername>";
        # repo = "cc-connect";
        # rev = "c31042d16700a9976c51b0ffad20781ed068a1f3";
        # hash = "sha256-wPdUo/oGVk9KunwPEf62MuViorwYr6LQ+S+F9/zRYoY=";
        owner = "chenhg5";
        repo = "cc-connect";
        rev = "0ad3b00e8b976d7e161620822d45705085721393";
        hash = "sha256-XaAWMfdZi8GWov9LfxoZCv9PrOVW0tAKbeH/cByEjhw=";
      };
      filter = path: type:
        let
          name = builtins.baseNameOf path;
        in
        name != ".git"
        && !(builtins.match "test_ws_[0-9a-f]+\\.json" name != null);
    };
    # vendorHash = "sha256-+tHlItgdNsKS2XbNXoLALQT1unqQjomr53hkhdmyWXE=";
    vendorHash = "sha256-c3A52vrHRRb7NcG1eh4cgg6HwvclIA9sqWlCtBxbSV0=";
    tags = [ "no_web" ];
    doCheck = false;
  };

  # 只让 cc-connect 启动的 Pi 发现聊天专用技能；本机的 pi 命令不受影响。
  piForCcConnect = pkgs.writeShellScriptBin "pi" ''
    export PATH="${lib.makeBinPath config.programs.pi-coding-agent.extraPackages}:$PATH"
    exec ${config.programs.pi-coding-agent.package}/bin/pi \
      --skill ${./skills/cc-connect-send} \
      --skill ${./skills/cc-connect-cron} \
      "$@"
  '';

  ccConnectStart = pkgs.writeShellScript "cc-connect-start" ''
    export PATH="${piForCcConnect}/bin:$PATH"
    exec ${cc-connect}/bin/cc-connect
  '';
in
{
  home.packages = [
    cc-connect
  ];

  systemd.user.services.cc-connect = {
    Unit = {
      Description = "cc-connect";
      After = [ "network-online.target" ];
    };
    Service = {
      ExecStart = "${ccConnectStart}";
      Restart = "always";
      RestartSec = 5;
    };
    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}

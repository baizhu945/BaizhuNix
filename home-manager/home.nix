{ config, pkgs, lib, ... }:


let
  stableTarball =
    fetchTarball
      "https://nixos.org/channels/nixos-26.11/nixexprs.tar.xz";
  stablePkgs = import stableTarball {
    config = {
      allowUnfree = true;
      allowInsecure = true;
    };
    system = pkgs.stdenv.hostPlatform.system;
  };
in
{
  imports = [
    ./aniplayer.nix
    ./wechat.nix
    ./drivinglab.nix
    ./acm.nix   # ACM-equivalent display colour management (see /etc/nixos/acm/)
    ./tts/tts-cosyvoice.nix
    ./ghostty/ghostty.nix
    ./lyrics/lyrics.nix
    ./theme/theme.nix
    ./unar/unar.nix
    ./waybar/waybar.nix
    ./showmethekey/showmethekey.nix
    ./agent/agent.nix
    ./mouse-trail/mouse-trail.nix
    ./noctalia-v5/noctalia-v5.nix
    ./luciole/luciole.nix
    ./nekomote  # niri: one interactive wallpaper service per output
    ./latex-ocr.nix
    ./pdf2zh/pdf2zh.nix
    ./bt11-control/bt11-control.nix
    ./aptx-adaptive/aptx-adaptive.nix  # ad-ctl：aptX Adaptive HQ/LL 模式切换
    ./catia/catia.nix   # CATIA V5 R20：cabextract 推导安装树 + Wine 前缀（声明式）
    ./matlab.nix  # MATLAB R2024b：官方安装器 + 破解（Wine，113 个产品全量）
  ];

  # ACM-equivalent automatic colour management: the session daemon computes a
  # display transform from each panel's profile and keeps it programmed in the
  # hardware (compositor gamma-control / DRM KMS).
  home.acm = {
    enable = true;
    reconcileSeconds = 5;
    # Selectors are EDID-derived (stable across boots); rename the labels freely
    # and get the hashes from `acm-ctl list`.
    displays = {
      internal = { match = "hash:380c4f83604eae61"; };   # 内置屏 MNG007DA5-3
      external = { match = "hash:4ce7d007462e9a2d"; };   # 外接屏 F24B40Q
    };
  };

  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = "<yourusername>";
  home.homeDirectory = "/home/<yourusername>";

  home.stateVersion = "26.11"; # Please read the comment before changing.

  nixpkgs.config = {
    cudaSupport = true;
    problems.handlers."gtk+".broken = "warn"; # OnlyOffice 有 gtk2 的依赖
  };

  news.entries = lib.mkForce [];

  # CUDA / 预编译 ML 依赖策略集中在 compact.nix。

  programs.onlyoffice.enable = true;

  programs.satty = {
    enable = true;
  };

  programs.zed-editor = {
    enable = true;
    userSettings = {
      ui_font_family = "Noto Sans Mono CJK HK";
      ui_font_size = 16;
      buffer_font_family = "Anthropic Mono CJK NF Full Lig Soft";
      buffer_font_size = 11;
    };
  };

  nixpkgs.overlays = with pkgs; [
    (self: super: {
      pi-coding-agent = super.pi-coding-agent.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          local nm="$out/lib/node_modules/pi-monorepo/node_modules"
          if [ -d packages/schema ]; then
            mkdir -p "$nm/@earendil-works"
            rm -rf "$nm/@earendil-works/pi-schema"
            cp -r packages/schema "$nm/@earendil-works/pi-schema"
          fi
        '';
        postInstallCheck = (old.postInstallCheck or "") + ''
          node --input-type=module -e \
            "await import('file://$out/lib/node_modules/pi-monorepo/node_modules/@earendil-works/pi-ai/dist/utils/validation.js')"
        '';
      });
    })
    (self: super: let
    in {
      geogebra6 = super.geogebra6.overrideAttrs (_: {
        version = "6-0-804-0";
        src = super.fetchurl {
          url = "https://download.geogebra.org/installers/6.0/GeoGebra-Linux64-Portable-6-0-804-0.zip";
          hash = "sha256-EU5Tf62TIuGujr34qnNORzs8Zqnx2YxaHsX6Vdbqm9c=";
        };
      });
    })
  ];

  home.packages = [
    # # Adds the 'hello' command to your environment. It prints a friendly
    # # "Hello, world!" when run.
    # pkgs.hello

    pkgs.pkg-config
    pkgs.yt-dlp
    pkgs.drawio
    pkgs.openutau
    pkgs.wlrctl
    pkgs.agent-browser
    pkgs.geogebra6
    pkgs.wtype
    pkgs.xdotool
    pkgs.imagemagick    
    pkgs.pandoc
    pkgs.pdftk
    pkgs.poppler
    pkgs.qpdf
    pkgs.ekho
    stablePkgs.localsend
    pkgs.tokei
    pkgs.kile
    pkgs.labplot
    stablePkgs.sage
    stablePkgs.octaveFull
    pkgs.maxima
    pkgs.kdePackages.cantor
    pkgs.seahorse
    stablePkgs.krita
    stablePkgs.kdePackages.kdenlive
    pkgs.gnome-calendar
    stablePkgs.mpvpaper
    pkgs.slurp
    pkgs.grim
    pkgs.translate-shell
    pkgs.onedrivegui
    pkgs.ookla-speedtest
    pkgs.mission-center
    pkgs.cmatrix
    pkgs.lolcat
    pkgs.qbittorrent
    pkgs.baidupcs-go
    pkgs.texstudio
    pkgs.qq
    stablePkgs.qalculate-gtk
    pkgs.brave
    pkgs.google-chrome
    pkgs.proton-vpn
    stablePkgs.haruna
    pkgs.nvtop
    pkgs.bilibili
    pkgs.spotify
    pkgs.matugen
    pkgs.dux-gop
    pkgs.cava
    pkgs.wl-mirror
    pkgs.glava

    (let
      pythonWithFix = pkgs.python3.override {
        packageOverrides = self: super: {
          pandas-stubs = super.pandas-stubs.overridePythonAttrs (_: {
            doCheck = false;
            doInstallCheck = false;
            pythonImportsCheck = [];
          });
        };
      };
    in pythonWithFix.withPackages (p: with p; [
      defusedxml lxml openpyxl pandas pdf2image pdfplumber
      pillow pypdf pytesseract reportlab
    ]))

    # # It is sometimes useful to fine-tune packages, for example, by applying
    # # overrides. You can do that directly here, just don't forget the
    # # parentheses. Maybe you want to install Nerd Fonts with a limited number of
    # # fonts?
    # (pkgs.nerdfonts.override { fonts = [ "FantasqueSansMono" ]; })

    # # You can also create simple shell scripts directly inside your
    # # configuration. For example, this adds a command 'my-hello' to your
    # # environment:
    # (pkgs.writeShellScriptBin "my-hello" ''
    #   echo "Hello, ${config.home.username}!"
    # '')

    (pkgs.writeShellScriptBin "nix-update" ''
      echo '<yourpassword>' | sudo -S nix-channel --update
      nix-channel --update
      echo '<yourpassword>' | sudo -S nixos-rebuild boot --upgrade
      home-manager build switch
    '')

    (pkgs.writeShellScriptBin "nix-clean" ''
      noctalia-compat notify Cleaning
      echo '<yourpassword>' | sudo -S nix-store --gc
      nix-store --gc
      echo '<yourpassword>' | sudo -S nix-collect-garbage --delete-old
      nix-collect-garbage --delete-old
      noctalia-compat notify "Clean Completed"
    '')

    (pkgs.writeShellScriptBin "git-update" (builtins.readFile ./script/git-update.sh))

    (pkgs.writeShellScriptBin "mount-win" '' 
      echo "<yourpassword>" | sudo -S mount /dev/disk/by-uuid/AEDB-5D56 /mnt/Windows/EFI/
      echo "<yourpassword>" | sudo -S mount /dev/disk/by-uuid/7CFAFFF4FAFFA892 /mnt/Windows/C
      echo "<yourpassword>" | sudo -S mount /dev/disk/by-uuid/00D8E718D8E70AAC /mnt/Windows/D
      echo "<yourpassword>" | sudo -S mount /dev/disk/by-uuid/8A324B9F324B8F5F /mnt/Windows/RECOVER
      echo "<yourpassword>" | sudo -S chown -R <yourusername> /mnt/Windows/C
      echo "<yourpassword>" | sudo -S chown -R <yourusername> /mnt/Windows/D
    '')

    (pkgs.writeShellScriptBin "umount-win" '' 
      echo "<yourpassword>" | sudo -S umount /mnt/Windows/EFI/
      echo "<yourpassword>" | sudo -S umount /mnt/Windows/C
      echo "<yourpassword>" | sudo -S umount /mnt/Windows/D
      echo "<yourpassword>" | sudo -S umount /mnt/Windows/RECOVER/
    '')

    (pkgs.writeShellScriptBin "deepseek-ocr" ''
      IMG=$(mktemp /tmp/deepseek-ocr-XXXXXX.png)

      grim -g "$(slurp)" "$IMG"

      if [ ! -s "$IMG" ]; then
          remove-without-permission -f "$IMG"
          exit 0
      fi

      yad \
          --progress \
          --title="OCR" \
          --text="正在识别..." \
          --pulsate \
          --no-buttons \
          --width=300 \
          --height=100 &
      YAD_PID=$!

      RESULT=$(ollama run deepseek-ocr:3b-gpu12 "$IMG\nFree OCR." 2>/dev/null)

      kill "$YAD_PID" 2>/dev/null

      remove-without-permission -f "$IMG"

      if [ -z "$RESULT" ]; then
          yad \
              --title="OCR 结果" \
              --text="OCR 识别失败，请重试。" \
              --button="关闭:0"
          ollama stop deepseek-ocr:3b-gpu12 2>/dev/null &
          exit 1
      fi

      TEXTFILE=$(mktemp /tmp/deepseek-ocr-text-XXXXXX.txt)
      echo "$RESULT" > "$TEXTFILE"

      OUTPUT=$(yad \
          --title="OCR 结果" \
          --text-info \
          --editable \
          --filename="$TEXTFILE" \
          --width=700 \
          --height=500 \
          --button="复制:0" \
          --button="关闭:1")

      RET=$?

      remove-without-permission -f "$TEXTFILE"

      if [ "$RET" -eq 0 ]; then
          echo -n "$OUTPUT" | wl-copy
      fi

      ollama stop deepseek-ocr:3b-gpu12 2>/dev/null &
    '')
  ];

  home.file = {
    # # Building this configuration will create a copy of 'dotfiles/screenrc' in
    # # the Nix store. Activating the configuration will then make '~/.screenrc' a
    # # symlink to the Nix store copy.
    # ".screenrc".source = dotfiles/screenrc;

    ".config/niri/config.kdl".source = ./script/niri-config.kdl;

    ".config/fastfetch/config.jsonc".source = ./script/fastfetch-config.jsonc;

    ".config/fcitx5/conf/classicui.conf".text = ''
      Theme=mellow-youlan-dark
    '';

    # Upstream removed the kwinblur variant; use its current dark theme.
    # The 31 px SVGs with 15 px side margins leave almost no center slice.
    # Keep usable slices and dark fallbacks on niri.
    ".local/share/fcitx5/themes/mellow-youlan-dark".source =
      pkgs.runCommand "fcitx5-mellow-youlan-dark-niri" { } ''
        mkdir -p "$out"
        cp -L ${pkgs.fcitx5-mellow-themes}/share/fcitx5/themes/mellow-youlan-dark/* "$out/"
        chmod u+w "$out/theme.conf"
        sed -i \
          -e '/^\[InputPanel\/Background\]$/,/^\[InputPanel\/Background\/Margin\]$/s/^Color=#ffffff$/Color=#151515/' \
          -e '/^\[InputPanel\/Background\/Margin\]$/,/^\[InputPanel\/Background\/OverlayClipMargin\]$/s/^\(Left\|Right\|Top\|Bottom\)=15$/\1=10/' \
          -e '/^\[InputPanel\/Highlight\]$/,/^\[InputPanel\/Highlight\/Margin\]$/s/^Color=#ffffff$/Color=#1781b5/' \
          -e '/^\[InputPanel\/Highlight\/Margin\]$/,/^\[InputPanel\/Highlight\/OverlayClipMargin\]$/s/^\(Left\|Right\)=15$/\1=10/' \
          "$out/theme.conf"
      '';

    ".config/translate-shell/init.trans".text = ''
      {
        :engine          "bing"
      }
    '';

    ".config/xdg-desktop-portal/niri-portals.conf".text = ''
      [preferred]
      default=wlr;gtk
      org.freedesktop.impl.portal.ScreenCast=wlr
      org.freedesktop.impl.portal.Screenshot=wlr
    '';

    ".config/alacritty/alacritty.toml".text = ''
      [font]
      normal = { family = "Noto Sans Mono CJK HK", style = "Regular" }
      size = 12
      offset = { x = 0, y = 0 }
      builtin_box_drawing = true

      [scrolling]
      history = 100000

      [cursor]
      style = { shape="Beam", blinking="off" }
      thickness = 0.2
    '';

    # # You can also set the file content immediately.
    # ".gradle/gradle.properties".text = ''
    #   org.gradle.console=verbose
    #   org.gradle.daemon.idletimeout=3600000
    # '';
  };

  home.sessionVariables = {
    # EDITOR = "emacs";
  };

  programs.gradle.enable = true;

  programs.joplin-desktop = {
    enable = true;
    settings = {
      "sync.interval" = 300;
      "sync.target" = 3;
    };
    package = pkgs.joplin-desktop.override { electron = pkgs.electron_43; };
  };

  systemd.user.services.battery-monitor = {
    Unit = {
      Description = "Battery discharge action trigger";
      After = [ "graphical-session.target" ];
      Wants = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "always";
      RestartSec = "5s";
      ExecStart =
        let
          script = pkgs.replaceVars ./script/battery-monitor.sh {
            upower   = pkgs.upower;
            grep     = pkgs.gnugrep;
            noctalia = config.programs.noctalia.package;
            jq       = pkgs.jq;
            wlrrandr = pkgs.wlr-randr;
          };
        in
        "${pkgs.bash}/bin/bash ${script}";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
  home.enableNixpkgsReleaseCheck = true;
}

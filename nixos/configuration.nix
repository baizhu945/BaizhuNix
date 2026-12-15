{ config, pkgs, lib,  ... }:

let
  stableTarball = fetchTarball "https://nixos.org/channels/nixos-26.11/nixexprs.tar.xz";
  
  # 注：新版 nixos-unstable 的 nixpkgs.config 会通过 deferredModuleWith 泄漏
  # pkgs/top-level/config.nix 的全部默认值（含 rewriteURL = null），而 nixos-26.05
  # 已把 rewriteURL 改为 function 类型，不再接受 null，导致 nixos-rebuild 报错。
  # 因此传给 stable nixpkgs 前剔除 rewriteURL（stable 会用自身默认 lib.id）。
  stablePkgs = import stableTarball {
    config = builtins.removeAttrs config.nixpkgs.config [ "rewriteURL" ];
  };

  unstableTarball = fetchTarball "https://nixos.org/channels/nixpkgs-unstable/nixexprs.tar.xz";
  unstablePkgs = import unstableTarball {
    config = builtins.removeAttrs config.nixpkgs.config [ "rewriteURL" ];
  };

  nix-alien-pkgs = import (
    builtins.fetchTarball {
      url = "https://github.com/thiagokokada/nix-alien/archive/df422df4324674417f91dee49bae401eef87c6ed.tar.gz";
      sha256 = "sha256-iW7BzSkv27lII5FvrB6kPRO0CzOZj8utOIpvcFWjHgw=";
    }
  ) { };

  fenix = import (
    builtins.fetchTarball "https://github.com/nix-community/fenix/archive/monthly.tar.gz"
  ) { };

  targetDpi = 144;

  # ---- NVIDIA 615.78.08 + patchelf 0.19.x 修复 ----
  # nixpkgs 现在用 patchelf 0.19.2 给 nvidia 驱动的预编译程序设置 interpreter/rpath。
  # 对 615.78.08 的 nvidia-smi / nvidia-powerd 等 ELF 可执行文件，0.19.2 重写段布局时
  # 会生成互相重叠的 LOAD 段，把 .dynamic 落进了只读映射；glibc 启动时在 dl_main 里写
  # DT_DEBUG 就会 SIGSEGV（表现为 nvidia-smi 一运行就段错误、nvidia-powerd 起不来）。
  # patchelf 0.15.2 生成的布局正确（615.71.09 时代就是用它构建的）。
  patchelf015 = pkgs.patchelf.overrideAttrs (_: {
    version = "0.15.2";
    src = pkgs.fetchurl {
      url = "https://github.com/NixOS/patchelf/releases/download/0.15.2/patchelf-0.15.2.tar.bz2";
      hash = "sha256-F3RfVkFZyOIo/EEtplogSLhGxLa0Igt3y/IkFuAvLXw=";
    };
    # 0.15.2 的测试套件在新 glibc 下会失败，跳过。
    doCheck = false;
  });

  nvidiaStable = config.boot.kernelPackages.nvidiaPackages.latest.overrideAttrs (old: {
    # 驱动的 builder.sh 在 installPhase 里直接用 PATH 中的 patchelf 处理
    # $out/lib/*.so.* 和 $bin/bin/{nvidia-smi,nvidia-powerd,...}，因此在这里换掉它。
    preInstall = builtins.concatStringsSep "\n" (lib.filter (x: x != null && x != "") [
      (old.preInstall or null)
      "export PATH=${patchelf015}/bin:$PATH"
    ]);
  });

  # Keep Assetto Corsa's 32-bit launchers from loading the full host font set.
  acFontConfig = pkgs.writeText "assetto-corsa-fontconfig.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <dir>/home/<yourusername>/.local/share/Steam/steamapps/compatdata/244210/pfx/drive_c/windows/Fonts</dir>
      <cachedir prefix="xdg">fontconfig/assetto-corsa</cachedir>
    </fontconfig>
  '';
in
{
  # ---- supergfxctl 99-nvidia-ac.rules 误杀 nvidia-powerd 修复 ----
  # supergfxctl 自带的 99-nvidia-ac.rules 是：
  #   SUBSYSTEM=="power_supply", ENV{POWER_SUPPLY_ONLINE}=="0", RUN+="systemctl --no-block stop nvidia-powerd.service"
  #   SUBSYSTEM=="power_supply", ENV{POWER_SUPPLY_ONLINE}=="1", RUN+="systemctl --no-block start nvidia-powerd.service"
  # 它没有限定设备类型，于是本机的 USB-C PD 电源
  # ucsi-source-psy-USBC000:001/002（TYPE=USB，没插 USB-C 充电器时 online 恒为 0）
  # 也满足条件：插拔任何 USB-C 设备产生的 udev change 事件都会执行
  # `systemctl stop nvidia-powerd.service`。nvidia-powerd 一退出，GPU 功耗上限就从
  # 115W（Dynamic Boost）回落到默认 55W；而且之后再没有 AC 事件来 start，就永久卡在 55W。
  # 修复：把规则收窄到只匹配交流适配器（ADP0，POWER_SUPPLY_TYPE=Mains）。
  nixpkgs.overlays = [
    (final: prev: {
      supergfxctl = prev.supergfxctl.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          substituteInPlace $out/lib/udev/rules.d/99-nvidia-ac.rules \
            --replace 'SUBSYSTEM=="power_supply",' 'SUBSYSTEM=="power_supply", ENV{POWER_SUPPLY_TYPE}=="Mains",'
        '';
      });
    })
  ];

  imports =
    [ 
      ./hardware-configuration.nix # Include the results of the hardware scan.

      ./grub-theme.nix
      ./llm-cuda.nix
      ./neovim.nix
      ./qemu-kvm/qemu-kvm.nix
      ./flatpak-pkgs.nix
      ./hifi.nix
      ./aptx-adaptive/pipewire-aptx-adaptive-module.nix
      ./zsh.nix
      ./customized-pkgs.nix
      ./anthropic-mono-cjk-nf.nix
      ./automount.nix
      ./rm-protection/rm-protection.nix
      ./acm/module.nix
      ./niri/niri.nix
      # ./ros2.nix
      # ./g14-kernel.nix
    ];

  # ACM-equivalent automatic display colour management (reverse-engineered
  # from Windows 11 ACM; see ~/Code/acm-re and /etc/nixos/acm/README.md)
  services.acm = {
    enable = true;
    user = "<yourusername>";
    # Stable, EDID-derived selectors (connector names change between boots).
    # `acm-ctl list` prints the identifiers of the connected displays.
    displays = {
      internal = { match = "hash:380c4f83604eae61"; mode = "auto"; };   # 内置屏 MNG007DA5-3
      external = { match = "hash:4ce7d007462e9a2d"; mode = "auto"; };   # 外接屏 F24B40Q
    };
  };

  _module.args.stablePkgs = stablePkgs; # 将 stablePkgs 传递给其他文件
 
  # swapDevices = [{
    # device = "/var/lib/swapfile";
    # size = 32*1024;
    # priority = 1;
  # }];

  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.pipewire.aptxAdaptive.enable = true;

  # BT11, GS3108T-PRO, Rapoo NearLink Mouse, MK870-PRO keyboard
  services.udev.extraRules = ''
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0a12", ATTRS{idProduct}=="4007", MODE="0660", GROUP="input", TAG+="uaccess"

   SUBSYSTEM=="hidraw", ATTRS{idVendor}=="05ac", ATTRS{idProduct}=="024f", MODE="0660", GROUP="input", TAG+="uaccess"

   SUBSYSTEM=="hidraw", ATTRS{idVendor}=="24ae", ATTRS{idProduct}=="186a", MODE="0660", GROUP="input", TAG+="uaccess"

   SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3151", ATTRS{idProduct}=="4015", MODE="0660", GROUP="input", TAG+="uaccess"
  '';

  # Bootloader.
  boot.loader = {
    grub = {
      enable = true;
      device = "nodev"; # "nodev" is used for UEFI
      efiSupport = true;
      useOSProber = true;
      devices = [ "nodev" ];
    };
    efi.canTouchEfiVariables = true;
  };

  # boot.kernelPackages = pkgs.linuxPackages_latest; 
  boot.kernelPackages = unstablePkgs.linuxPackages_zen; # 7.3.4-zen1 has a BUG, so I need nixpkgs that provides zen2

  hardware.cpu.intel.updateMicrocode = true;

  boot.initrd.kernelModules = [ 
    "nvidia"
    "nvidia_modeset"
  ];

  boot.kernel.sysctl = {
    "kernel.unprivileged_userns_clone" = 1;
  };

  boot.kernelParams = [ 
    "acpi_backlight=native"
    "nvidia.NVreg_TemporaryFilePath=/var/tmp"
    "nvidia-drm.modeset=1"
    "nvidia_drm.fbdev=1"
    "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
    "nvidia-modeset.hdmi_deepcolor=0" # 修复 Nvidia 显卡通过 HDMI 输出不支持 2K 75Hz 的问题
  ];

  boot.extraModprobeConfig = ''
    options hid_apple fnmode=2
    options nvidia-drm color_pipeline=0
  '';

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      intel-media-driver  # For Intel iGPU video decoding
      intel-vaapi-driver  # VA-API for Intel
      libva-vdpau-driver  # VDPAU bridge
      libvdpau-va-gl  # GL bridge
      nvidia-vaapi-driver  # NVIDIA VA-API for hardware video acceleration in apps like Kazumi
    ];
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };
  powerManagement.enable = true;
  services.thermald.enable = true;
  services.upower.enable = true;
  
  services.colord.enable = true;

  environment.variables = {
    KDE_WALLET_DISABLE = "1";
    KDE_WALLET_BACKEND = "none";
    NIXPKGS_ALLOW_UNFREE = "1";
    NIXPKGS_ALLOW_INSECURE = "1";
    fish_greeting = "";
    QS_ICON_THEME = "Fluent";
    NIXOS_OZONE_WL = "1";
    QT_AUTO_SCREEN_SCALE_FACTOR = "1";
    GDK_DPI_SCALE = "1.0";
    PATH = "/usr/bin:$PATH"; # Fixed Kazumi in NixOS BUG (Caused by NixOS)
  };

  nix.package = pkgs.lixPackageSets.lix_2_96.lix;


  nixpkgs.config = {
    cudaSupport = true;

    android_sdk.accept_license = true; # Support for Android SDK
  };
  nix.settings = {
    # Lix 从 nix.conf 读取 nix-path；仅设置 NIX_PATH 不会加入用户的 channels。
    # Home Manager 的独立模式需要在此显式注册用户已安装的 channel。
    # 显式配置时保留 NixOS 默认的 nixpkgs、nixos-config 和 root channels。
    nix-path = [
      "nixpkgs=/nix/var/nix/profiles/per-user/root/channels/nixos"
      "nixos-config=/etc/nixos/configuration.nix"
      "/nix/var/nix/profiles/per-user/root/channels"
      "home-manager=/home/<yourusername>/.nix-defexpr/channels/home-manager"
    ];
    auto-optimise-store = true;
    experimental-features = [ "nix-command" "flakes" ];
    substituters = [
      "https://cache.nixos-cuda.org"
    ];
    trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  networking.hostName = "nixos"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Asia/Shanghai";

  # Select internationalisation properties.
  i18n.defaultLocale = "zh_CN.UTF-8";
  i18n.extraLocales = [ "en_US.UTF-8/UTF-8"  "ja_JP.UTF-8/UTF-8" ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        fcitx5-gtk
        qt6Packages.fcitx5-chinese-addons
        fcitx5-pinyin-zhwiki
        fcitx5-pinyin-moegirl
        fcitx5-mellow-themes
        kdePackages.fcitx5-qt
      ];
    };
  };

  systemd.user.services.fix-xwayland-dpi = {
    description = "Fix DPI for XWayland in Niri";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    # 等待 Niri 启动完成后运行
    after = [ "graphical-session.target" ]; 
    serviceConfig = {
      Type = "oneshot";
      # 这是一个循环检测脚本，直到 XWayland 启动并设置好 DPI
      ExecStart = pkgs.writeShellScript "fix-dpi" ''
        # 等待 DISPLAY 变量可用（最多等10秒）
        for i in {1..10}; do
          if [ -n "$DISPLAY" ]; then
            ${pkgs.xrdb}/bin/xrdb -merge <<EOF
Xft.dpi: ${toString targetDpi}
EOF
            ${pkgs.xprop}/bin/xprop -root -f _XWAYLAND_GLOBAL_OUTPUT_SCALE 32c -set _XWAYLAND_GLOBAL_OUTPUT_SCALE 2
            break
          fi
          sleep 1
        done
      '';
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  fonts.packages = with pkgs; [
    lxgw-wenkai
    lxgw-neoxihei
    lxgw-fusionkai
    lxgw-wenkai-tc
    lxgw-wenkai-screen

    vista-fonts
    vista-fonts-chs
    vista-fonts-cht
    liberation_ttf

    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    wqy_zenhei

    noto-fonts-color-emoji
    fira-code
    fira-code-symbols
    mplus-outline-fonts.githubRelease
    dina-font
    proggyfonts
    sarasa-gothic

    nerd-fonts.fira-code
    nerd-fonts.fira-mono
    nerd-fonts.space-mono
    nerd-fonts.droid-sans-mono
    nerd-fonts.code-new-roman
    nerd-fonts.dejavu-sans-mono
    nerd-fonts.noto
    nerd-fonts.liberation
  ];

  # Firefox 153 wrapper regression: missing GSettings schemas in wrapper.
  # Prepend schema paths to XDG_DATA_DIRS so Firefox can read
  # GTK font settings (org.gnome.desktop.interface.font-name) from any
  # launch method (desktop launcher, Niri keybind, terminal).
  # extraInit runs AFTER the auto-generated XDG_DATA_DIRS → prepends correctly.
  environment.extraInit = ''
    export XDG_DATA_DIRS="${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}:$XDG_DATA_DIRS"
    export XDG_DATA_DIRS="${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}:$XDG_DATA_DIRS"
  '';

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "zh_CN.UTF-8";
    LC_IDENTIFICATION = "zh_CN.UTF-8";
    LC_MEASUREMENT = "zh_CN.UTF-8";
    LC_MONETARY = "zh_CN.UTF-8";
    LC_NAME = "zh_CN.UTF-8";
    LC_NUMERIC = "zh_CN.UTF-8";
    LC_PAPER = "zh_CN.UTF-8";
    LC_TELEPHONE = "zh_CN.UTF-8";
    LC_TIME = "zh_CN.UTF-8";
  };

  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  services.xserver = {
    enable = true;
  };

  services.displayManager.noctalia-greeter = {
    enable = true;
    settings = {
      appearance = {
        password_style = "random";
        hide_logo = true;
        theme_mode = "dark";
        font_family = "Noto Sans Mono CJK HK";
        scheme = "Synced";
        wallpaper = {
          path = builtins.fetchurl "https://w.wallhaven.cc/full/d8/wallhaven-d8pyvo.jpg";
          blur = 0.1;
          tint = 0.3;
        };
        palette = {
          primary = "#81D3DD";
          on_primary = "#00363B";
          secondary = "#B1CBCF";
          on_secondary = "#1C3437";
          tertiary = "#B8C6EA";
          on_tertiary = "#22304C";
          error = "#FFB4AB";
          on_error = "#690005";
          surface = "#0E1415";
          on_surface = "#DEE4E4";
          surface_variant = "#1A2121";
          on_surface_variant = "#BEC8C9";
          outline = "#3F484A";
          shadow = "#000000";
          hover = "#B8C6EA";
          on_hover = "#22304C";
        };
      };
      idle.timeout = 0;
      keyboard.numlock = true;
      cursor.theme = "breeze_cursors";
      output = {
        use_synced_settings = false;
        scales = "China Star Optoelectronics Technology Co., Ltd MNG007DA5-3:1.8; SKYDATA S.P.A. F24B40Q:1.6";
      };
    };
  };

  services.iio-niri = {
    enable = true;
    package = pkgs.iio-niri;
  };
  security.polkit = {
    enable = true;
    enablePkexecWrapper = true;
  };
  security.soteria.enable = true;
  
  # 为 btop 创建特权包装器
  security.wrappers.btop = {
    source = "${pkgs.btop-cuda}/bin/btop";   # 原始二进制路径
    capabilities = "cap_sys_ptrace,cap_dac_read_search+ep";  # 所需能力
    owner = "root";
    group = "root";
  };

  programs.steam = {
    enable = true;
    protontricks.enable = true;
    # Assetto Corsa / Content Manager: pin a runner compatible with native .NET.
    extraCompatPackages = [
      (pkgs.proton-ge-bin.overrideAttrs (old: {
        version = "GE-Proton9-20";
        toolName = "GE-Proton9-20";
        steamDisplayName = "GE-Proton9-20";
        src = pkgs.fetchzip {
          url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/GE-Proton9-20/GE-Proton9-20.tar.gz";
          hash = "sha256-1twCv81KO1fcRcIb4H7VtAjtcKrX+DymsYdf885eOWo=";
        };
        # Let nixpkgs patch the Python launcher first, then wrap the patched copy.
        postFixup = (old.postFixup or "") + ''
          mv "$steamcompattool/proton" "$steamcompattool/proton-real"
          cp ${pkgs.writeScript "proton-ac-fontconfig" ''
            #!${pkgs.runtimeShell}
            acCompatPath="''${STEAM_COMPAT_DATA_PATH:-}"
            acCompatPath="''${acCompatPath%/}"

            if [[ "''${SteamAppId:-}" == 244210 ||
                  "''${SteamGameId:-}" == 244210 ||
                  "$acCompatPath" == */compatdata/244210 ]]; then
              export FONTCONFIG_FILE=${acFontConfig}
            fi

            exec "''${0%/*}/proton-real" "$@"
          ''} "$steamcompattool/proton"
        '';
      }))
    ];
  };

  programs.obs-studio = {
    enable = true;
    package = (
      pkgs.obs-studio.override {
        cudaSupport = true;
      }
    );
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      waveform
      obs-pipewire-audio-capture
      obs-gstreamer
      obs-vkcapture
      input-overlay
    ];
  };

  xdg = {
    portal = {
      enable = true;
      wlr.enable = true;
      config = {
        niri = {
          "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ]; # or "kde"
        };
      };
      extraPortals = with pkgs; [
        xdg-desktop-portal-wlr
        xdg-desktop-portal-gtk
      ];
    };
    icons.fallbackCursorThemes = [ "breeze_cursors" ];
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  services.libinput.touchpad.disableWhileTyping = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.<yourusername> = {
    isNormalUser = true;
    description = "<yourusername>";
    extraGroups = [ 
      "networkmanager" 
      "wheel" 
      "docker"
      "ydotool"
      "input"
    ];
  };

  security.sudo.extraConfig = ''
    Defaults insults
    Defaults pwfeedback
    Defaults timestamp_type=global
  '';

  services.flatpak.enable = true;
  systemd.services.flatpak-repo = {
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.flatpak ];
    script = ''
      flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    '';
  };

  services.udisks2.enable = true;

  nixpkgs.config = {
    allowUnfree = true;
    nvidia.acceptLicense = true;
  };

  programs.ghidra.enable = true;

  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.ydotool.enable = true;

  programs.clash-verge = {
    enable = true;
    group = "wheel";
    tunMode = true;
    serviceMode = true;
    package = stablePkgs.clash-verge-rev;
  };

  programs.foot = {
    enable = true;
    settings = {
      main = {
        font = "Anthropic Mono CJK NF Full Lig Soft:size=11";
      };
      mouse = {
        hide-when-typing = "yes";
      };
    };
  };

  # Automatically creates a loader in /lib/* to avoid patching stuff
  # To disable it temporarily use
  # unset NIX_LD
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      # Needed by latexocr
      libxkbfile krb5 brotli libxcb-cursor stdenv.cc.cc zlib fuse3 icu nss openssl curl expat wayland libglvnd libxcb-wm      libxcb-image     libxcb-keysyms  libxcb-render-util libxcb-cursor   libx11 libxcursor libxext libxi libxrender libxtst libxkbcommon fontconfig freetype dbus glib libpng libjpeg

      # PhotoCraft (winit dlopens libwayland-client, libxkbcommon, libvulkan, libEGL)
      mesa egl-wayland libgbm

      #Needed by Kazumi
      harfbuzz webkitgtk_4_1 libsoup_3 libepoxy libayatana-indicator libXv 
      libayatana-appindicator ayatana-ido gnutls libunwind libarchive pulseaudio

      # List by default
      zlib zstd stdenv.cc.cc curl openssl attr libssh bzip2 libxml2 acl libsodium util-linux xz systemd
      
      # Someone's additions
      libxcomposite libxtst libxrandr libxext libx11 libxfixes libGL libva 
      pipewire libxcb libxdamage libxshmfence libxxf86vm libelf

      # Required
      glib 

      # Inspired by steam
      # https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/st/steam/package.nix#L36-L85
      networkmanager vulkan-loader libgbm libdrm libxcrypt coreutils pciutils zenity
      # glibc_multi.bin # Seems to cause issue in ARM
      
      # # Without these it silently fails
      libxinerama libxcursor libxrender libxscrnsaver libxi libsm libice 
      nspr nss cups libcap SDL2 libusb1 dbus-glib ffmpeg
      # Only libraries are needed from those two
      libudev0-shim
      
      # needed to run unity
      gtk3      icu      libnotify      gsettings-desktop-schemas
      
      # Verified games requirements
      libxt libxmu libogg libvorbis SDL SDL2_image glew_1_10 libidn tbb
      # Other things from runtime
      flac freeglut libjpeg libpng libsamplerate libmikmod libtheora 
      libtiff pixman speex SDL_image SDL_ttf SDL_mixer SDL2_ttf SDL2_mixer 
      libcaca libcanberra      
      libgcrypt libvpx librsvg libxft libvdpau
      # ...
      # Some more libraries that I needed to run programs
      pango      cairo      atk      gdk-pixbuf      fontconfig      freetype      dbus      alsa-lib      expat
      # for blender
      libxkbcommon

      libxcrypt-legacy # For natron
      libGLU # For natron

      # Appimages need fuse, e.g. https://musescore.org/fr/download/musescore-x86_64.AppImage
      fuse e2fsprogs
    ];
  };  

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = [
    pkgs.libreoffice
    pkgs.sqlite
    pkgs.yad
    pkgs.python3
    pkgs.vulkan-tools
    
    pkgs.android-tools
    pkgs.kotlin

    pkgs.flutter

    pkgs.unar pkgs.rar pkgs.unzip pkgs.unrar pkgs.p7zip

    pkgs.pciutils
    pkgs.file
    pkgs.go
    pkgs.ungoogled-chromium
    stablePkgs.blender
    pkgs.testdisk
    pkgs.ext4magic
    pkgs.mediainfo
    pkgs.glib
    pkgs.gnumake
    pkgs.xrdb
    pkgs.xprop
    pkgs.hw-probe
    pkgs.efibootmgr
    pkgs.gcc
    pkgs.libva-utils
    pkgs.brightnessctl
    pkgs.mesa-demos
    pkgs.wlr-randr
    pkgs.portaudio
    pkgs.sox
    pkgs.python314Packages.huggingface-hub
    pkgs.jq
    pkgs.lsd
    pkgs.lsof
    pkgs.evtest
    pkgs.conda
    pkgs.showmethekey
    pkgs.libnotify
    pkgs.tree
    # nixos-unstable's current Friture pulls PyQt5 through Python 3.14,
    # whose wheel build is not compatible with the available SIP ABI yet.
    # Keep the same Friture release from the already-used stable channel.
    stablePkgs.friture
    pkgs.btop-cuda
    pkgs.wget
    pkgs.gh
    pkgs.audacious
    pkgs.audacious-plugins
    pkgs.binutils
    pkgs.usbutils
    pkgs.nirius
    pkgs.chameleos
    pkgs.networkmanagerapplet
    
    pkgs.vulnix pkgs.nix-init pkgs.nurl pkgs.noogle-search nix-alien-pkgs.nix-alien pkgs.nix-index pkgs.nix-prefetch pkgs.nix-prefetch-hg pkgs.nix-prefetch-svn pkgs.nix-prefetch-git pkgs.nix-prefetch-cvs pkgs.nix-prefetch-bzr pkgs.nix-prefetch-pijul pkgs.nix-prefetch-darcs pkgs.nix-prefetch-github pkgs.nix-prefetch-fossil pkgs.nix-prefetch-docker pkgs.nix-prefetch-scripts

    fenix.complete.toolchain
    pkgs.psmisc
    pkgs.wl-clipboard
    pkgs.harfbuzz
    pkgs.mpv-unwrapped
    stablePkgs.app2unit
    pkgs.xwayland-satellite
    pkgs.alsa-utils
    pkgs.quickshell
    
    pkgs.fastfetch pkgs.foodfetch pkgs.gitfetch pkgs.cpufetch pkgs.ramfetch pkgs.onefetch
    
    pkgs.exfatprogs pkgs.ntfsprogs-plus pkgs.ntfs3g
    pkgs.nodejs
    pkgs.os-prober
    
    pkgs.kdePackages.breeze-icons pkgs.kdePackages.breeze

    pkgs.thunderbird-bin
    pkgs.texlivePackages.dvipng
    # The unstable TeX Live Asymptote environment currently pulls PyQt5
    # through Python 3.14; use the matching stable-channel TeX Live closure.
    stablePkgs.texliveFull
    pkgs.miktex
    pkgs.pwvucontrol
    pkgs.coppwr

    pkgs.wineWow64Packages.stagingFull pkgs.winetricks pkgs.wineWow64Packages.waylandFull
  ];

  programs.git = {
    enable = true;
    lfs.enable = true;

    # 只把 GitHub 的 push 改为 SSH，不改写 fetch URL。
    # NixOS 求值时可能以 root 通过 HTTPS 获取公开 Git 输入；若使用
    # insteadOf，会迫使 root 使用 SSH，并触发 root 的 host-key 检查。
    # pushInsteadOf 保留 HTTPS fetch，同时避免 Git push 回退到 ksshaskpass。
    config = {
      init.defaultBranch = "main";

      url."git@github.com:".pushInsteadOf = [
        "https://github.com/"
        "https://www.github.com/"
      ];
      url."git@gist.github.com:".pushInsteadOf = "https://gist.github.com/";

      # HTTPS fetch/认证的稳定后备；不要使用 ${pkgs.gh}/bin/gh，因为该
      # Nix store 路径会随更新失效。稳定的 /run/current-system 路径会跟随
      # 当前系统切换，不会指向已被 GC 的旧版本。
      credential."https://github.com".helper = [
        ""
        "!/run/current-system/sw/bin/gh auth git-credential"
      ];
      credential."https://gist.github.com".helper = [
        ""
        "!/run/current-system/sw/bin/gh auth git-credential"
      ];
    };
  };

  programs.java.enable = true;

  programs.atop = {
    enable = true;
    atopRotateTimer.enable = true;
    setuidWrapper.enable = true;
    atopService.enable = true;
    atopacctService.enable = true;
    atopgpu.enable = true;
    netatop.enable = true;
  };

  services.asusd.enable = true;
  services.supergfxd.enable = true;
  services.power-profiles-daemon.enable = true;
  # ppd 默认仅 D-Bus 懒激活（Type=dbus），开机早期激活超时(>25s)导致 noctalia/dms 启动时
  # PowerProfiles 初始化失败、插件异常；改为开机自启，保证 shell 启动时它已就绪
  systemd.services.power-profiles-daemon.wantedBy = [ "multi-user.target" ];

  services.gvfs.enable = true;

  networking.firewall.enable = false;

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia = {
    open = true;
    nvidiaSettings = true;
    dynamicBoost.enable = true;
    package = nvidiaStable;
    modesetting.enable = true;
    powerManagement.enable = true;
  };

  programs.gpu-screen-recorder.enable = true;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.11"; # Did you read the comment?
}

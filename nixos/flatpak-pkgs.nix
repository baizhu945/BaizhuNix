{ config, pkgs, lib,  ... }:

let
  nix-flatpak = builtins.fetchTarball {
    url = "https://github.com/gmodena/nix-flatpak/archive/20d42f0ee98c9fe9f85e8d1de474f1409ed10d05.tar.gz";
    sha256 = "sha256-0H8jDwR4Kegb3heaTrH1ftbgKfZVDT8JE+46uXxDy/Q=";
  };
in
{
  imports = [
    "${nix-flatpak}/modules/nixos.nix"
  ];

  environment.systemPackages = with pkgs; [
    nix-flatpak
    flatpak-xdg-utils
    sndio  # libsndio.so.7 for Kazumi (missing from GNOME runtime)
  ];

  # Configure nix-flatpak
  services.flatpak = {
    packages = [
      "io.github.Predidit.Kazumi"
      "cn.feishu.Feishu"
      "com.gopeed.Gopeed"
    ];
  };
}

{ pkgs, ... }:

let
  rev = "7df27ad3f526b9b56822f4d2bb75c6edf615564e";
  src = builtins.fetchTarball {
    url = "https://github.com/noctalia-dev/luciole/archive/${rev}.tar.gz";
    sha256 = "sha256-Ov2nCrnJ7XRJJvP8MIqmqVZEfSLxpI8BRmPW6ycaZ2I=";
  };
  luciole = pkgs.callPackage "${src}/nix/package.nix" {
    buildRevision = builtins.substring 0 7 rev;
  };
in
{
  imports = [ "${src}/nix/home-module.nix" ];

  programs.luciole = {
    enable = true;
    package = luciole;
    settings = ./settings.toml;
  };
}

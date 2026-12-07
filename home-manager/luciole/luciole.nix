{ pkgs, ... }:

let
  rev = "b29a8d329ce2c1a2b45e47d010512c5a3a97e8c3";
  src = builtins.fetchTarball {
    url = "https://github.com/<yourusername>/luciole/archive/${rev}.tar.gz";
    sha256 = "sha256-u1KAlpmsBcYwz5AerJTwRd5Lmx1o151vUoL1edGh8CM=";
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

{ pkgs, ... }:

let
  rev = "0c276c85a07aad54c3bae41800bb303b201f97b0";
  src = builtins.fetchTarball {
    url = "https://github.com/noctalia-dev/luciole/archive/${rev}.tar.gz";
    sha256 = "sha256-8qRaWb6zlTNtE8VqUDfF4P7pDaUX28mzwXPzgXFaDt4=";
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

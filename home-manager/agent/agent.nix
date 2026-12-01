{ config, lib, pkgs, ... }:

{
  imports = [
    ./codex/codex.nix
    ./agy/agy.nix
    ./dsh/dsh.nix
    ./pi/pi.nix

    ./cc-connect.nix
  ];
}

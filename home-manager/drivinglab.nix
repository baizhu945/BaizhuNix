{ config, pkgs, ... }:

let
  src = builtins.fetchGit {
    url = "https://github.com/<yourusername>/DrivingLab.git";
    ref = "main";
  };
in
{
  home.packages = [ (import src { inherit pkgs; }) ];
  xdg.dataFile."driving-lab/ac-controls.ini".source = config.lib.file.mkOutOfStoreSymlink
    "${config.xdg.dataHome}/Steam/steamapps/compatdata/244210/pfx/drive_c/users/steamuser/Documents/Assetto Corsa/cfg/controls.ini";
}

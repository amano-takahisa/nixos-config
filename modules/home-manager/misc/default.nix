{
  config,
  lib,
  pkgs,
  ...
}:

let
  libUtils = import ../../../lib { inherit lib; };
in
{
  imports = libUtils.importSubdirectoriesWithDefault ./.;

  xdg.desktopEntries.orca = {
    name = "Orca";
    comment = "Orca development workspace";
    exec = ''${pkgs.appimage-run}/bin/appimage-run "${config.home.homeDirectory}/Applications/orca/orca-linux.appimage" %U'';
    icon = "applications-development";
    terminal = false;
    categories = [ "Development" ];
  };
}

{ pkgs, ... }:

{
  home.packages = [ (import ../../../../lib/rustdesk.nix { inherit pkgs; }) ];
}

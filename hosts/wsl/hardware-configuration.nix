# WSL hardware configuration - Minimal setup for the WSL environment
{ lib, ... }:

{
  imports = [ ];

  # WSL does not use a traditional bootloader.
  boot.isContainer = true;

  # Networking is managed by the WSL host.
  networking.dhcpcd.enable = false;
  networking.useHostResolvConf = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}

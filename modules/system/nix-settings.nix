# Nix configuration and binary cache settings
# This module centralizes Nix daemon configuration including:
# - Binary cache substituters for faster rebuilds
# - Build optimization settings for parallelization
# - Flakes and experimental features
{ config, ... }:

let
  # `max-jobs` only accepts an integer or "auto" (all logical cores); nix.conf
  # cannot express "half of the cores". Pure flake evaluation also cannot read
  # the host's CPU count, so declare the logical cores per host and halve them.
  logicalCores = {
    sx2 = 4; # old Intel laptop (2C/4T)
    msi = 8; # conservative; kept at 4 jobs, which already avoids OOM
    tw = 16;
    wsl = 4; # conservative; kept at 2 jobs, which already avoids OOM
  };
  hostCores = logicalCores.${config.networking.hostName} or 4;
  # Limit parallelism within each build as well as the number of builds.
  buildCores = {
    sx2 = 2;
    msi = 4;
    tw = 2;
    wsl = 2;
  };
in
{
  nix.settings = {
    # Enable flakes and new nix command
    experimental-features = [
      "nix-command"
      "flakes"
    ];

    # Trusted users for nix daemon
    trusted-users = [ "root" ];

    # Binary cache substituters
    # These pre-built binary caches significantly reduce rebuild times
    substituters = [
      "https://cache.nixos.org" # Official NixOS cache
      "https://nix-community.cachix.org" # Community packages (nixvim, plasma-manager, home-manager)
      "https://numtide.cachix.org" # Development tools (devenv, treefmt)
    ];

    # Public keys for verifying cached packages
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE="
    ];

    # Build optimization settings
    max-jobs = builtins.div hostCores 2; # Half the host's logical cores
    cores = buildCores.${config.networking.hostName} or 1;

    # Network optimization
    http-connections = 128; # Enable parallel downloads from multiple caches

    # Fallback behavior
    fallback = true; # Build from source if binary cache fetch fails

    # Logging
    keep-build-log = true; # Keep build logs for debugging

    # Reduce warnings for git-tracked flakes
    warn-dirty = false;
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}

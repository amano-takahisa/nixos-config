# Nix configuration and binary cache settings
# This module centralizes Nix daemon configuration including:
# - Binary cache substituters for faster rebuilds
# - Build optimization settings for parallelization
# - Flakes and experimental features
{ config, ... }:

let
  # Per-host build limits account for memory pressure as well as CPU capacity.
  maxJobs = {
    msi = 4;
    tw = 4; # Keep the desktop responsive while building CUDA packages.
    wsl = 2;
  };
  # Limit parallelism within each build as well as the number of builds.
  buildCores = {
    msi = 4;
    tw = 4;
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
    max-jobs = maxJobs.${config.networking.hostName} or 2;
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

#!/usr/bin/env bash

set -e

# NixOS rebuild script with unfree packages enabled
# Usage: ./rebuild.sh [host] [operation]
# Example: ./rebuild.sh sx2 switch

# HOST=${1:-sx2}
HOST=${1:-$HOSTNAME}
OPERATION=${2:-switch}

export NIXPKGS_ALLOW_UNFREE=1

# Use the target generation's limits before its nix.conf is active.
BUILD_LIMITS=$(nix eval --impure --raw --no-write-lock-file \
  ".#nixosConfigurations.$HOST.config.nix.settings" \
  --apply 'settings: "${toString settings.max-jobs} ${toString settings.cores}"')
read -r MAX_JOBS BUILD_CORES <<<"$BUILD_LIMITS"

echo "Run: sudo -E nixos-rebuild $OPERATION --flake .#$HOST --impure --max-jobs $MAX_JOBS --cores $BUILD_CORES"
sudo -E nixos-rebuild "$OPERATION" --flake .#"$HOST" --impure \
  --max-jobs "$MAX_JOBS" --cores "$BUILD_CORES"

echo "Build complete!"

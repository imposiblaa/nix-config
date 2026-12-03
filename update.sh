#!/usr/bin/env bash
# Rebuild the system, then the home-manager config, for this machine.
#   ./update.sh        switch to the new system now, then home-manager
#   ./update.sh boot   use the new system from the next boot (no home-manager)
# This rebuilds from flake.lock as it is; run `nix flake update` first to
# pull newer packages.
set -euo pipefail
cd "$(dirname "$0")"

host=$(hostname)

if [[ "${1:-}" == "boot" ]]; then
  sudo nixos-rebuild boot --flake ".#$host"
else
  sudo nixos-rebuild switch --flake ".#$host"
  ./hmrebuild.sh
fi

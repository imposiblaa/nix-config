#!/usr/bin/env bash
# Rebuild the home-manager config for this user on this machine (no sudo).
#   ./hmrebuild.sh        normal rebuild
#   ./hmrebuild.sh -lim   at most 4 build jobs at once (lighter on RAM/CPU)
set -euo pipefail
cd "$(dirname "$0")"

target=".#$(whoami)@$(hostname)"

if [[ "${1:-}" == "-lim" ]]; then
  echo "Max jobs 4"
  home-manager switch --flake "$target" --option max-jobs 4
else
  home-manager switch --flake "$target"
fi

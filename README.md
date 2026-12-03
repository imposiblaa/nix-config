# My NixOS Configs

The system and home configurations I run on my laptop (Chip), as a Nix flake.

## Commands

```bash
./update.sh             # rebuild the system, then home-manager (sudo)
./update.sh boot        # rebuild the system for the next boot only
./hmrebuild.sh          # rebuild home-manager only (no sudo)
nix flake update        # pull newer versions of every input, then rebuild
nix fmt                 # format all .nix files
nix flake check         # check everything evaluates
nix develop             # shell with home-manager, alejandra, nixd, nvd
```

## Layout

```
flake.nix                 inputs, and the list of hosts (mkHost / mkHome)
hosts/
  chip/                   the laptop
    configuration.nix     its system config
    hardware-configuration.nix
    home.nix              cn's home-manager config on it
modules/
  nixos/                  system pieces a host can import (nix settings, nvidia, hyprland...)
  home-manager/           user pieces (hyprland settings, vscode, freecad...)
  shared/                 imported by both: nixpkgs settings, the Stylix theme
overlays/  pkgs/          package tweaks and custom packages
ags/  qs/                 shell/bar sources that home-manager copies into ~/.config
```

New files must be `git add`ed before Nix can see them.

## Adding a machine

1. On it, run `nixos-generate-config` and copy `hardware-configuration.nix` into `hosts/<name>/`.
2. Write `hosts/<name>/configuration.nix`, importing `../../modules/shared/nixpkgs.nix`, `../../modules/nixos/nix.nix` and whatever else it needs.
3. Add `<Name> = mkHost "<name>";` under `nixosConfigurations` in flake.nix, and a `mkHome` entry if it gets home-manager.

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Deploy Commands

```bash
# NixOS system rebuild (requires sudo)
sudo nixos-rebuild switch --flake .#Chip
# or: ./update.sh

# Home Manager rebuild (no sudo)
home-manager switch --flake .#cn@Chip
# or: ./hmrebuild.sh

# Format nix files
nix fmt

# Shell with home-manager, alejandra, nixd, nvd
nix develop

# Check that everything evaluates
nix flake check
```

The formatter is `alejandra` (configured in flake.nix). There are no tests or linters configured.

AGS changes are deployed via `hmrebuild.sh` — Home Manager copies `ags/` to `~/.config/ags/`. To restart the bar after deploy: `ags quit; ags run --gtk4 ~/.config/ags/app.ts`.

## Architecture

This is a NixOS + Home Manager flake, laid out per host. Today there is one host (`Chip`, the laptop) and user (`cn`). The desktop environment is Hyprland with an AGS v2 (Astal) status bar.

### Flake Structure

- `flake.nix` — Entry point. `mkHost "<dir>"` builds `nixosConfigurations.<Name>` from `hosts/<dir>/configuration.nix`; `mkHome {dir = "<dir>";}` builds `homeConfigurations."<user>@<Name>"` from `hosts/<dir>/home.nix`. Stylix's module is added to both.
- `hosts/chip/` — Everything specific to the laptop: `configuration.nix` (system), `hardware-configuration.nix` (generated), `home.nix` (user). Home Manager runs **standalone**, not as a NixOS module, so `nixos-rebuild` does not rebuild the home config; run both (`./update.sh`).
- `modules/nixos/` — System modules: `nix.nix` (Nix settings, gc), nvidia, hyprland (session + binary cache), vim, eduroam.
- `modules/home-manager/` — User modules: `hyprland/` (keybinds/settings/services), ags, vscode, freecad, qs.
- `modules/shared/` — Modules imported by both NixOS and Home Manager: `nixpkgs.nix` (overlays, allowUnfree) and `stylix.nix` (the theme). Change the wallpaper or color scheme here, once.
- `overlays/default.nix` — Exposes custom packages (`pkgs/`) and `pkgs.unstable` from nixpkgs-unstable.
- `shell.nix` — The `nix develop` shell.

To add a host: create `hosts/<dir>/` with its `configuration.nix` (import `../../modules/shared/nixpkgs.nix`, `../../modules/nixos/nix.nix` and whatever else it needs) and `hardware-configuration.nix`, then add `<Name> = mkHost "<dir>";` in flake.nix.

### Theming

Stylix with the gruvbox-dark base16 scheme, configured once in `modules/shared/stylix.nix`. It auto-themes most apps (hyprland, kitty, waybar, wofi, mako, hyprlock). AGS is **not** auto-themed — instead, `modules/home-manager/ags.nix` generates `_colors.scss` from Stylix's base16 palette and writes it to `~/.config/ags/_colors.scss`. AGS styles import this file. VSCode is explicitly excluded from Stylix theming.

### AGS Bar (ags/)

TypeScript + GTK4 shell using Astal (AGS v2). Entry point: `app.ts`. Uses `astal/gtk4` bindings.

- `bar/` — Bar components: `Bar.tsx` (layout), `Workspaces.tsx`, `Media.tsx`, `SystemInfo.tsx` (right-side pills for cpu, ram, network, bluetooth, volume, battery, clock, weather)
- `popups/` — Click-to-open popup windows for each system pill. All popups use `PopupWindow.tsx` as a wrapper and are managed by `popupManager.ts` (handles mutual exclusion — only one popup open at a time).
- `style.scss` — All styles. Imports `_colors.scss` (generated at build time, not checked in).
- `icons.ts` — Nerd Font icon constants.

The bar is launched by Hyprland's `exec-once`: `ags run --gtk4 ~/.config/ags/app.ts`. AGS is wrapped in `modules/home-manager/ags.nix` to include GTK4 and Astal typelib paths in `GI_TYPELIB_PATH`.

When testing AGS it is acceptable to run directly on the pre-home-manager files located here using `ags run --gtk4 ./ags/app.ts`

### Hyprland Config

Split across two files:
- `modules/nixos/hyprland.nix` — Enables the Hyprland session at the system level.
- `modules/home-manager/hyprland/` — All user settings (Lua config): keybinds, monitor layout, window rules, animations, autostart in `settings.nix`; uses hyprsplit (6 workspaces per monitor). `services.nix`, `waybar.nix` (kept as fallback) and `stylix.nix` configure mako, hypridle, hyprlock and the Stylix targets.

## Things to Consider
- nix will not see any files created until they are added to git (failure to add newly created files to git WILL cause errors)

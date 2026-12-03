# Quickshell island

## Running and applying changes
Quickshell runs as the systemd user service `quickshell` (modules/home-manager/qs.nix), started with the session by Hyprland's start hook.

- `home-manager switch --flake .#cn@Chip` (or `nixos-rebuild switch`) restarts it by itself when anything in `qs/` changed. No logout needed.
- New binds in `hyprland/settings.nix` apply with `hyprctl reload`. The start hook (autostart) only runs when Hyprland starts.
- `systemctl --user restart quickshell` restarts it by hand, `journalctl --user -u quickshell -f` shows its log.
- Live QML hacking: set `qs.liveEdit = "/path/to/nix-config/qs";` in your home config (once). `~/.config/quickshell` then links to the repo instead of the Nix store, and quickshell reloads whenever you save a file.

## Debugging the island
`qs ipc call island debug true` (or `QS_DEBUG=1` in the service) logs every open / close with who closed it and after how many ms.

## Brightness
The brightness keys run `brightnessctl` from the Hyprland session, then tell the island (`qs ipc call brightness poke`), which reads the real value back (and watches `/sys/class/backlight/*/actual_brightness`). Needs `brightnessctl` installed (it is) and, if setting fails with a permission error, the `video` group and udev rules (`nixos/configuration.nix`). `QS_DEBUG=1` logs what it read.

## Animation speed
All durations live in `qs/Theme.qml`: `animFast` (hover/press, 80ms), `animFade` (fades, 100ms), `animMorph` (island shape changes, 150ms), `animTheme` (theme color crossfade, 200ms), all scaled by `animSpeed` (1 = as designed, 0.5 = twice as fast, 0 = no animation). Curves are ease-out, no bounce.

# Themes

One JSON file per theme. `scripts/themectl` reads them, the island's theme picker (`SUPER+T`, or `qs ipc call island themes`) switches between them live.

Every theme can have a `wallpaper`; the picker shows it as a thumbnail next to the palette swatches. The wallpapers of the shipped manual themes in `wallpapers/` are generated placeholder gradients from each palette, swap in real ones whenever.

Shipped themes live here (this folder is linked into `~/.config/quickshell/themes/` by home-manager). Your own go in `~/.config/quickshell-themes/` (writable, no rebuild, wins on a name clash). The file name is the theme id.

## Manual theme

```json
{
  "name": "Rosé Pine",
  "mode": "dark",
  "wallpaper": "~/.config/quickshell-wallpapers/wallpaper2.png",
  "colors": {
    "bg0": "#191724", "bg1": "#1f1d2e", "bg2": "#26233a",
    "text": "#e0def4", "textSecondary": "#908caa", "muted": "#6e6a86",
    "accent": "#9ccfd8", "success": "#31748f", "error": "#f6c177", "critical": "#eb6f92"
  }
}
```

- `mode`: `dark` or `light`. Switches GTK's color scheme preference.
- `wallpaper` (optional): shown as a thumbnail in the picker and set as the wallpaper when the theme is applied (needs hyprpaper). `~/`, absolute, or relative to the theme file.
- `colors` are the roles `qs/Theme.qml` has: three surfaces (`bg0` darkest/page, `bg1`, `bg2` raised), three text tones, `accent`, and `success` / `error` (warning) / `critical`.
- Optional `colors.ansi`: 16 terminal colors for kitty. Otherwise they are derived from the roles.

## Generated theme

```json
{
  "name": "Waterfall",
  "mode": "dark",
  "generate": {
    "from": "wallpaper",
    "image": "~/.config/quickshell-wallpapers/wallpaper.png",
    "tool": "matugen",
    "scheme": "scheme-tonal-spot",
    "prefer": "saturation",
    "setWallpaper": true
  }
}
```

- `prefer` (matugen 4.1+ only; 4.0 always takes the first source color): how to pick the source color when the image has several.
- `tool`: `matugen` (Material You; `scheme` is any matugen `--type`) or `wallust` (palette extraction, closer to pywal).
- `mode` (or `generate.mode`): `dark` / `light`, default dark.
- The palette is generated once and cached in `~/.local/state/quickshell/theme/cache/`, keyed on the image, tool, mode and scheme, so changing any of them regenerates it and everything else is instant.
- `setWallpaper: false` keeps the current wallpaper.

## What switches live

| Where | How |
| --- | --- |
| Quickshell (the island, workspace dots, battery, ...) | recolored in-process, colors crossfade |
| Hyprland border colors | `hyprctl eval 'hl.config({ general = { col = ... } })'` |
| kitty | `kitty @ set-colors --all --configured` over its remote-control socket, plus an `include` for new windows |
| GTK 4 / libadwaita light-dark preference | `gsettings set org.gnome.desktop.interface color-scheme` |
| Wallpaper | `hyprctl hyprpaper wallpaper` |

Not live: anything Stylix generates at build time (hyprlock, wofi, the GTK/Qt theme files themselves, VS Code). Those keep the Stylix palette until the next `home-manager switch`. The saved choice is in `~/.local/state/quickshell/theme/current`.

## Editing and live reload
- In the picker, press `E` on a theme: swatches for every color, pick one (click or Tab), type a hex or drag H/S/L, the shell previews as you go. `Save` (or Enter) writes `~/.config/quickshell-themes/<id>.json`; shipped themes are copied to `<id>-custom` instead of being edited. `Discard` (or Escape) throws the changes away. The editor labels each color with its Rosé Pine name (base, surface, overlay, muted, subtle, text, love, gold, pine, foam) and what it does in the shell. Below the sliders are colors pulled from the theme's wallpaper, with a method selector (matugen scheme types tonal / vibrant / expressive / fidelity / content, or wallust k-means / full scan, each cached): select a role, click a suggestion to assign it, tweak with hex or H/S/L. Saving writes plain manual colors.
- Saving a theme file in your editor re-applies it right away when it is the active or previewed theme.

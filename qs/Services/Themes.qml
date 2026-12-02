pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Global theme switching. scripts/themectl resolves themes (and generates palettes from wallpapers) and pushes them to kitty,
// Hyprland, GTK and the wallpaper; this singleton keeps the list and recolors the shell itself, live.
// Theme.qml's colors animate, so a switch is a crossfade.
Singleton {
  id: root

  readonly property string script: Quickshell.shellPath("scripts/themectl")

  property var themes: []        // resolved themes, see themes/README.md
  property string current: ""    // id of the applied theme
  property string previewing: "" // id being previewed (shell colors only), "" when not previewing
  property bool loading: false

  readonly property var shown: themes.find(t => t.id === (previewing !== "" ? previewing : current)) ?? null

  function paint(theme) {
    const c = theme.colors;
    for (const k of ["bg0", "bg1", "bg2", "text", "textSecondary", "accent", "muted", "success", "error", "critical"]) {
      if (c[k]) Theme[k] = c[k];
    }
  }

  // Show what's ready right away, then fill in wallpaper themes as their palettes get generated
  function refresh() {
    loading = true;
    fastProc.exec([script, "list-fast"]);
    listProc.exec([script, "list"]);
  }

  // Look at a theme in the shell only: no files touched, nothing remembered
  function preview(id) {
    const t = themes.find(t => t.id === id);
    if (!t) return;
    previewing = id;
    paint(t);
  }

  function endPreview() {
    if (previewing === "") return;
    previewing = "";
    const t = themes.find(t => t.id === current);
    if (t) paint(t);
  }

  // Make it the theme: recolors the shell and pushes to the other apps
  function apply(id) {
    const t = themes.find(t => t.id === id);
    if (t) { previewing = ""; current = id; paint(t); }
    applyProc.exec([script, "apply", id]);
  }

  function next(step) {
    if (themes.length === 0) return;
    const i = Math.max(0, themes.findIndex(t => t.id === current));
    apply(themes[(i + (step ?? 1) + themes.length) % themes.length].id);
  }

  Component.onCompleted: startupProc.exec([script, "current"])

  // Startup: paint the saved theme right away, then push it to the apps that don't remember it (hyprland border colors)
  Process {
    id: startupProc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const t = JSON.parse(this.text);
          root.current = t.id;
          root.paint(t);
          externalsTimer.start();
        } catch (e) {}
      }
    }
  }

  Timer {
    id: externalsTimer
    interval: 2500 // let hyprland and the other autostarts settle
    onTriggered: {
      externalsProc.exec([root.script, "externals"]);
      root.refresh(); // also warms the wallpaper palette cache, so the picker opens instantly
    }
  }
  Process { id: externalsProc }

  Process {
    id: fastProc
    stdout: StdioCollector {
      onStreamFinished: {
        // the full list may already be in
        if (root.themes.length > 0 && !root.loading) return;
        try { root.themes = JSON.parse(this.text); } catch (e) {}
      }
    }
  }

  Process {
    id: listProc
    stdout: StdioCollector {
      onStreamFinished: {
        root.loading = false;
        try { root.themes = JSON.parse(this.text); } catch (e) {}
      }
    }
  }

  Process { id: applyProc }

  // qs ipc call theme set rose-pine | next | prev | reload
  IpcHandler {
    target: "theme"
    function set(id: string): void {
      if (root.themes.length === 0) listProc.exec([root.script, "list"]);
      root.apply(id);
    }
    function next(): void { root.next(1) }
    function prev(): void { root.next(-1) }
    function reload(): void { root.refresh() }
  }
}

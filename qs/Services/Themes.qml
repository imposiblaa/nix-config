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

  readonly property var roles: ["bg0", "bg1", "bg2", "text", "textSecondary", "muted", "accent", "success", "error", "critical"]

  function paintColors(c) {
    for (const k of roles) if (c[k]) Theme[k] = c[k];
    Theme.iris = c.iris ?? fallbackIris(c);
    Theme.rose = c.rose ?? fallbackRose(c);
  }

  // iris: the accent turned a fifth of the way around the color wheel; rose: critical softened toward the text color
  function fallbackIris(c) {
    const a = Qt.color(c.accent ?? Theme.accent);
    if (a.hslHue < 0) return Qt.tint(a, Qt.alpha(c.critical ?? Theme.critical, 0.5));
    return Qt.hsla((a.hslHue + 0.2) % 1, a.hslSaturation, a.hslLightness, 1);
  }
  function fallbackRose(c) {
    return Qt.tint(c.critical ?? Theme.critical, Qt.alpha(c.text ?? Theme.text, 0.35));
  }

  function paint(theme) { paintColors(theme.colors) }

  // Swap one resolved theme into the list (after its file changed or was saved)
  function replaceTheme(t) {
    const i = themes.findIndex(x => x.id === t.id);
    const copy = themes.slice();
    if (i >= 0) copy[i] = t; else copy.push(t);
    themes = copy;
  }

  // Live reload: saving the theme file you're looking at re-applies it right away
  property bool editing: false // the editor owns the colors while it's open
  FileView {
    path: root.shown?.file ?? ""
    watchChanges: true
    onFileChanged: if (!root.editing && root.shown) reloadProc.exec([root.script, "show", root.shown.id])
  }

  Process {
    id: reloadProc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const t = JSON.parse(this.text);
          root.replaceTheme(t);
          if (t.id === root.current && root.previewing === "") {
            root.paint(t);
            applyProc.exec([root.script, "apply", t.id]); // the other apps too
          } else if (t.id === root.previewing) root.paint(t);
        } catch (e) {}
      }
    }
  }

  // Save a theme from the editor into the user's theme folder, then select it
  function save(id, theme, makeCurrent) {
    saveProc.pendingId = id;
    saveProc.pendingCurrent = makeCurrent;
    saveProc.exec([script, "save", id, JSON.stringify(theme)]);
  }

  Process {
    id: saveProc
    property string pendingId
    property bool pendingCurrent
    onExited: {
      showProc.pendingCurrent = pendingCurrent;
      showProc.exec([root.script, "show", pendingId]);
    }
  }

  Process {
    id: showProc
    property bool pendingCurrent
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const t = JSON.parse(this.text);
          root.replaceTheme(t);
          if (showProc.pendingCurrent) root.apply(t.id);
        } catch (e) {}
      }
    }
  }

  // Colors pulled from an image by one method, as rows of hex, for the editor's suggestions (cached by themectl)
  property var suggestions: ({})   // method -> rows
  property string suggestionsBusy: ""
  property string suggestError: ""
  function suggest(image, method) {
    const key = image + "|" + method;
    if (suggestions[key]) return;
    suggestionsBusy = key;
    suggestError = "";
    suggestProc.key = key;
    suggestProc.exec([script, "suggest", image, method]);
  }
  Process {
    id: suggestProc
    property string key
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const copy = Object.assign({}, root.suggestions);
          copy[suggestProc.key] = JSON.parse(this.text);
          root.suggestions = copy;
        } catch (e) {}
        root.suggestionsBusy = "";
      }
    }
    stderr: StdioCollector {
      onStreamFinished: {
        const msg = this.text.trim();
        if (msg !== "") {
          root.suggestError = msg;
          console.warn("themectl suggest: " + msg);
          IslandState.log("themectl suggest failed: " + msg);
        }
      }
    }
    onExited: code => { if (code !== 0 && root.suggestError === "") root.suggestError = "themectl suggest exited with code " + code; }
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

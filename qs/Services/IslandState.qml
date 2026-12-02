pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Which expanded island view is open, and on which screen.
// Transient states (osd, notifications, track peek) are driven by their own services.
Singleton {
  id: root

  property string view: ""   // "" | "overview" | "launcher" | "power" | "wifi" | "bluetooth" | "center" | "themes"
  property string screen: "" // screen name the view is open on

  function open(v, screenName) {
    screen = screenName ?? Hyprland.focusedMonitor?.name ?? "";
    view = v;
  }

  function close() {
    view = "";
  }

  // Pressing the key again closes it, unless focus moved to another monitor, then it follows
  function toggle(v, screenName) {
    const target = screenName ?? Hyprland.focusedMonitor?.name ?? "";
    if (view === v && screen === target) close();
    else open(v, target);
  }

  // The monitor it was open on went away
  Connections {
    target: Quickshell
    function onScreensChanged() {
      if (root.view !== "" && !Quickshell.screens.some(s => s.name === root.screen)) root.close();
    }
  }

  // `qs ipc call island launcher` etc, for keybinds
  IpcHandler {
    target: "island"
    function overview(): void { root.toggle("overview") }
    function launcher(): void { root.toggle("launcher") }
    function power(): void { root.toggle("power") }
    function themes(): void { root.toggle("themes") }
    function center(): void { root.toggle("center") }
    function wifi(): void { root.toggle("wifi") }
    function bluetooth(): void { root.toggle("bluetooth") }
    function close(): void { root.close() }
  }
}

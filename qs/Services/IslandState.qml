pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Which expanded island view is open, and on which screen.
// Transient states (osd, notifications, track peek) are driven by their own services.
Singleton {
  id: root

  property string view: ""   // "" | "overview" | "launcher" | "power" | "wifi" | "bluetooth"
  property string screen: "" // screen name the view is open on

  function open(v, screenName) {
    screen = screenName ?? Hyprland.focusedMonitor?.name ?? "";
    view = v;
  }

  function close() {
    view = "";
  }

  function toggle(v, screenName) {
    if (view === v) close();
    else open(v, screenName);
  }

  // `qs ipc call island launcher` etc, for keybinds
  IpcHandler {
    target: "island"
    function overview(): void { root.toggle("overview") }
    function launcher(): void { root.toggle("launcher") }
    function power(): void { root.toggle("power") }
    function wifi(): void { root.toggle("wifi") }
    function bluetooth(): void { root.toggle("bluetooth") }
    function close(): void { root.close() }
  }
}

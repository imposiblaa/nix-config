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

  // Debug logging: QS_DEBUG=1 in the environment, or `qs ipc call island debug true`. Logs go to the journal when quickshell
  // runs as the user service: journalctl --user -u quickshell -f
  property bool debug: Quickshell.env("QS_DEBUG") === "1"
  function log(msg) {
    if (debug) console.log("[island " + (Date.now() % 100000) + "] " + msg);
  }

  property double openedAt: 0

  function open(v, screenName) {
    screen = screenName ?? Hyprland.focusedMonitor?.name ?? "";
    log("open " + v + " on '" + screen + "' (was '" + view + "')");
    view = v;
    openedAt = Date.now();
  }

  // `reason` says who closed it, so a log shows what is closing the island unexpectedly
  function close(reason) {
    if (view === "") return;
    log("close '" + view + "' after " + (Date.now() - openedAt) + "ms, reason: " + (reason ?? "unknown"));
    view = "";
  }

  // Pressing the key again closes it, unless focus moved to another monitor, then it follows
  function toggle(v, screenName) {
    const target = screenName ?? Hyprland.focusedMonitor?.name ?? "";
    log("toggle " + v + " target '" + target + "'");
    if (view === v && screen === target) close("toggle");
    else open(v, target);
  }

  // The monitor it was open on went away
  Connections {
    target: Quickshell
    function onScreensChanged() {
      if (root.view !== "" && !Quickshell.screens.some(s => s.name === root.screen)) root.close("screen " + root.screen + " went away");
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
    function close(): void { root.close("ipc") }
    function debug(on: bool): void { root.debug = on }
  }
}

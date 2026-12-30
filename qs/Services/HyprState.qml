pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// What the island needs to know about Hyprland beyond the workspace/monitor models: is the focused workspace showing a fullscreen window?
Singleton {
  id: root

  property bool fullscreen: false

  function refresh() {
    if (!proc.running) proc.exec(["hyprctl", "activeworkspace", "-j"]);
  }

  Process {
    id: proc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const fs = JSON.parse(this.text).hasfullscreen === true;
          if (fs !== root.fullscreen) {
            root.fullscreen = fs;
            IslandState.log("fullscreen on focused workspace: " + fs);
          }
        } catch (e) {}
      }
    }
  }

  // events that can change it
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      const n = event.name;
      if (n === "fullscreen" || n === "workspacev2" || n === "focusedmonv2" || n === "closewindow" || n === "movewindowv2" || n === "activewindowv2")
        root.refresh();
    }
  }

  Component.onCompleted: refresh()
}

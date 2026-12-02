pragma Singleton

import QtQuick
import Quickshell

Singleton {
  property color bg0: "#191724"
  Behavior on bg0 { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color bg1: "#1f1d2e"
  Behavior on bg1 { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color bg2: "#26233a"
  Behavior on bg2 { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }

  property color text: "#e0def4"
  Behavior on text { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color textSecondary: "#908caa"
  Behavior on textSecondary { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color accent: "#9ccfd8"
  Behavior on accent { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color muted: "#6e6a86"
  Behavior on muted { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }

  property color success: "#31748f"
  Behavior on success { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color error: "#f6c177"
  Behavior on error { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
  property color critical: "#eb6f92"
  Behavior on critical { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }

  property string font: "Bitter"
  property string terminal: "kitty" // what terminal apps from the launcher run in
  property string iconFont: "JetBrainsMono Nerd Font Mono"

  // Dynamic island
  property real pillHeight: 40
  property real cardRadius: 20
  property real pad: 20 // side padding inside expanded faces
}
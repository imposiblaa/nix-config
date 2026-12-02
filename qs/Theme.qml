pragma Singleton

import QtQuick
import Quickshell

Singleton {
  property color bg0: "#191724"
  property color bg1: "#1f1d2e"
  property color bg2: "#26233a"

  property color text: "#e0def4"
  property color textSecondary: "#908caa"
  property color accent: "#9ccfd8"
  property color muted: "#6e6a86"

  property color success: "#31748f"
  property color error: "#f6c177"
  property color critical: "#eb6f92"

  property string font: "Bitter"
  property string terminal: "kitty" // what terminal apps from the launcher run in
  property string iconFont: "JetBrainsMono Nerd Font Mono"

  // Dynamic island
  property real pillHeight: 40
  property real cardRadius: 20
  property real pad: 20 // side padding inside expanded faces
}
pragma Singleton

import QtQuick
import Quickshell

Singleton {
  property color bg0: "#191724"
  Behavior on bg0 { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color bg1: "#1f1d2e"
  Behavior on bg1 { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color bg2: "#26233a"
  Behavior on bg2 { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }

  property color text: "#e0def4"
  Behavior on text { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color textSecondary: "#908caa"
  Behavior on textSecondary { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color accent: "#9ccfd8"
  Behavior on accent { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color muted: "#6e6a86"
  Behavior on muted { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }

  property color success: "#31748f"
  Behavior on success { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color error: "#f6c177"
  Behavior on error { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color critical: "#eb6f92"
  Behavior on critical { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }

  // Extra accents (Rosé Pine's iris and rose), used by the overview's stats. Optional in theme files: missing ones are derived
  // from the accent and critical colors (Services/Themes.qml), so every theme works.
  property color iris: "#c4a7e7"
  Behavior on iris { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }
  property color rose: "#ebbcba"
  Behavior on rose { ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic } }

  property string font: "Bitter"
  property string terminal: "kitty" // what terminal apps from the launcher run in
  property string iconFont: "JetBrainsMono Nerd Font Mono"

  // Dynamic island
  property real pillHeight: 40
  property real cardRadius: 20
  // Animation timing, all in one place. animSpeed scales everything: 1 = as designed, 0.5 = twice as fast, 0 = no animation.
  property real animSpeed: 1.0
  readonly property int animFast: Math.round(80 * animSpeed)     // hover, press, small color changes
  readonly property int animFade: Math.round(100 * animSpeed)    // fades in and out
  readonly property int animMorph: Math.round(150 * animSpeed)   // the island changing shape, expanding, collapsing
  readonly property int animTheme: Math.round(200 * animSpeed)   // theme colors crossfading

  // Notification popups: how long a normal one stays up (ms). Apps that ask for longer are capped at notifTimeoutMax;
  // while more are queued each gets notifTimeoutBurst. Critical ones collapse into the clock's dot instead.
  property int notifTimeout: 3600
  property int notifTimeoutMax: 7000
  property int notifTimeoutBurst: 1800

  property real pad: 20 // side padding inside expanded faces
}
import QtQuick
import qs

// One "face" of the dynamic island. Fades and settles in when shown, gets out of the way quickly when hidden.
Item {
  id: page

  property bool shown: false

  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter

  transformOrigin: Item.Top
  opacity: shown ? 1 : 0
  scale: shown ? 1 : 0.97
  visible: opacity > 0
  enabled: shown

  Behavior on opacity {
    SequentialAnimation {
      // content fades in as the island is already moving, and gets out of the way quickly
      PauseAnimation { duration: page.shown ? Math.round(Theme.animFast * 0.4) : 0 }
      NumberAnimation { duration: page.shown ? Theme.animFade : Math.round(Theme.animFast * 0.8); easing.type: Easing.OutCubic }
    }
  }
  Behavior on scale {
    NumberAnimation { duration: Theme.animMorph; easing.type: Easing.OutCubic }
  }
}

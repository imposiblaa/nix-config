import QtQuick

// One "face" of the dynamic island. Fades and settles in when shown, gets out of the way quickly when hidden.
Item {
  id: page

  property bool shown: false

  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter

  transformOrigin: Item.Top
  opacity: shown ? 1 : 0
  scale: shown ? 1 : 0.94
  visible: opacity > 0
  enabled: shown

  Behavior on opacity {
    SequentialAnimation {
      // let the island start morphing before the new content shows up
      PauseAnimation { duration: page.shown ? 90 : 0 }
      NumberAnimation { duration: page.shown ? 200 : 110; easing.type: Easing.OutCubic }
    }
  }
  Behavior on scale {
    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
  }
}

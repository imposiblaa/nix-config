import QtQuick
import qs

// Tiny bouncing bars, the island's "something is playing" tell
Item {
  id: bars

  property bool playing: true
  property color color: Theme.accent
  property real phase: 0

  implicitWidth: 14
  implicitHeight: 14

  NumberAnimation on phase {
    from: 0
    to: Math.PI * 2
    duration: 1100
    loops: Animation.Infinite
    running: bars.playing && bars.visible
  }

  Row {
    anchors.centerIn: parent
    spacing: 2
    Repeater {
      model: 3
      Rectangle {
        required property int index
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        radius: 1.5
        height: bars.playing
          ? 4 + 10 * Math.abs(Math.sin(bars.phase * (1 + index * 0.35) + index * 1.3))
          : 4
        color: Qt.alpha(bars.color, 0.85)
        Behavior on height { enabled: !bars.playing; NumberAnimation { duration: 200 } }
      }
    }
  }
}

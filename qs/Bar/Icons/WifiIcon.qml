import QtQuick
import qs

// Signal bars in the same quiet style as the battery: a muted outline of what could be, lit up to the current level
Item {
  id: icRoot

  property real level: 0 // 0..1
  property bool off: false
  property color litColor: Theme.text
  property color dimColor: Theme.textSecondary

  readonly property int bars: 4
  readonly property int lit: off ? 0 : level <= 0 ? 0 : Math.max(1, Math.ceil(level * bars - 0.001))

  implicitHeight: 15
  implicitWidth: implicitHeight * 1.15

  Row {
    anchors.fill: parent
    spacing: width * 0.07

    Repeater {
      model: icRoot.bars

      Rectangle {
        required property int index
        anchors.bottom: parent.bottom
        width: (icRoot.width - 3 * icRoot.width * 0.07) / 4
        height: icRoot.height * (0.35 + 0.65 * (index + 1) / icRoot.bars)
        radius: width / 2
        color: index < icRoot.lit ? Qt.alpha(icRoot.litColor, 0.7) : Qt.alpha(icRoot.dimColor, 0.28)
        Behavior on color { ColorAnimation { duration: Theme.animFade } }
      }
    }
  }
}

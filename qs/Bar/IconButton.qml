import QtQuick
import qs

// Small round glyph button
Rectangle {
  id: btn

  property string icon
  property color iconColor: Theme.textSecondary
  property real size: 30
  readonly property bool hovered: mouse.containsMouse
  signal clicked()

  implicitWidth: size
  implicitHeight: size
  radius: size / 2
  color: hovered ? Theme.bg2 : "transparent"
  Behavior on color { ColorAnimation { duration: Theme.animFast } }

  Text {
    anchors.centerIn: parent
    text: btn.icon
    font.family: Theme.iconFont
    font.pixelSize: btn.size * 0.52
    color: btn.iconColor
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    onClicked: btn.clicked()
  }
}

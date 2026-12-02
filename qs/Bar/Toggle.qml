import QtQuick
import qs

// Small pill switch
Rectangle {
  id: sw

  property bool checked: false
  signal toggled()

  implicitWidth: 38
  implicitHeight: 22
  radius: height / 2
  color: checked ? Qt.alpha(Theme.accent, 0.85) : Theme.bg2
  Behavior on color { ColorAnimation { duration: 150 } }

  Rectangle {
    width: 16
    height: 16
    radius: 8
    anchors.verticalCenter: parent.verticalCenter
    x: sw.checked ? parent.width - width - 3 : 3
    color: sw.checked ? Theme.bg0 : Theme.textSecondary
    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 150 } }
  }

  MouseArea {
    anchors.fill: parent
    onClicked: sw.toggled()
  }
}

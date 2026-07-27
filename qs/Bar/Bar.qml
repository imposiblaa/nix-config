import Quickshell
import QtQuick
import QtQuick.Layouts
import qs

Scope {

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      property real margin: 10

      screen:modelData

      anchors {
        top: true
        left: true
        right: true
      }

      margins {
        top: 12
      }

      implicitHeight: 40
      color: Qt.alpha(Theme.bg0, 0.2)

      Rectangle {
        anchors.centerIn: clockContainer;
        implicitHeight: clockContainer.height
        implicitWidth: clock.implicitWidth + (this.height)
        radius: this.height / 2
        color: Qt.alpha(Theme.bg0, 0.7);
      }
      Item {
        id: clockContainer
        anchors.centerIn: parent
        implicitHeight: 40
        implicitWidth: clock.implicitWidth
        Clock {
          anchors.fill: parent
          anchors.margins: parent.margin
          id: clock
        }
      }
    }
  }
}
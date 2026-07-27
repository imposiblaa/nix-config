import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs

Scope {

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panelRoot
      required property ShellScreen modelData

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


      // Workspaces --------------------------------------------------------------------------------------------------
      Item {
        id: wsContainer

        property bool isMonFocused: Hyprland.monitorFor(panelRoot.screen).id === Hyprland.focusedMonitor.id
        property real ws: isMonFocused ? Hyprland.focusedWorkspace.id : this.ws
        property real localWs: ((ws - 1) % 6) + 1

        anchors.left: parent.left
        anchors.leftMargin: 12 + (parent.height - wsLayout.implicitHeight) / 2
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: wsLayout.implicitWidth
        implicitHeight: wsLayout.implicitHeight
        RowLayout {
          anchors.fill: parent
          id: wsLayout
          anchors.centerIn: parent
          spacing: 12
          Repeater {
            model: 6
            Rectangle {
              property bool isActive: true
              property real dotRadius: (index + 1) === wsContainer.localWs ? 5 : 4
              implicitHeight: dotRadius * 2
              implicitWidth: dotRadius * 2
              radius: dotRadius
              color: Qt.alpha((index + 1) === wsContainer.localWs ? (wsContainer.isMonFocused ? Theme.accent : Theme.textSecondary) : Theme.muted, 0.7)
            }
          }
        }
      }


      // Clock ----------------------------------------------------------------------------------------------------------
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
          id: clock
        }
      }
    }
  }
}
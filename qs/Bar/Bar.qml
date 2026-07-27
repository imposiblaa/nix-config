import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs

import "Icons"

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
      color: Qt.alpha(Theme.bg0, 0.0)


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


      // Battery --------------------------------------------------------------------------------------------------------
      Item {
        id: batContainer
        anchors.right: parent.right
        anchors.rightMargin: 12 + (parent.height - this.implicitHeight) / 2
        anchors.verticalCenter: parent.verticalCenter

        implicitWidth: batIcon.implicitWidth
        implicitHeight: batIcon.implicitHeight


        BatteryIcon {
          id: batIcon
          anchors.centerIn: parent
          anchors.fill: parent
          implicitHeight: 20
          implicitWidth: this.implicitHeight * (158.187 / 76.058)

          readonly property var batColors: [
            { max: 0.10, color: Theme.critical },
            { max: 0.20, color: Theme.error },
            { max: 0.95, color: Theme.text },
            { max: 2.00, color: Theme.accent }
          ]

          level: UPower.displayDevice.percentage


          innerColor: batColors.find(t => this.level < t.max).color
        }
      }
    }
  }
}
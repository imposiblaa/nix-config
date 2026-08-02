import Quickshell
import Quickshell.Wayland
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

      anchors {
        top: true
        left: true
        right: true
      }

      margins {
        top: 12
      }

      screen:modelData

      WlrLayershell.layer: WlrLayer.Top

      color: "transparent"

      exclusiveZone: 40
      implicitHeight: 400

      mask: Region {
        item: widgetContainer
      }

      Item {
        id: barRoot

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        

        width: parent.width

        property real margin: 10



        implicitHeight: 40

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
                required property real index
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


        // Dynamic island ----------------------------------------------------------------------------------------------------------
        Rectangle {
          id: widgetContainer
          anchors.top: parent.top
          anchors.horizontalCenter: parent.horizontalCenter

          implicitHeight: clockContainer.implicitHeight
          implicitWidth: clock.implicitWidth + (this.height)
          radius: this.height / 2
          color: Qt.alpha(Theme.bg0, 0.9);

          state: "clock" // Hyprland.monitorFor(panelRoot.screen).id === 1 ? "clock" : "menu"

          states: [

            State {
              name: "clock"
              PropertyChanges {
                clockContainer.visible: true
                widgetContainer.implicitHeight: clockContainer.implicitHeight
                widgetContainer.implicitWidth: clockContainer.implicitWidth + widgetContainer.height
              }
            },

            State {
              name: "menu"
              PropertyChanges {
                menuContainer.visible: true
                widgetContainer.implicitHeight: menuContainer.implicitHeight
                widgetContainer.implicitWidth: menuContainer.implicitWidth
                widgetContainer.radius: 20
              }
            }
          ]
          Item {
            id: clockContainer
            anchors.centerIn: parent
            implicitHeight: 40
            implicitWidth: clock.implicitWidth
            visible: false
            Clock {
              anchors.fill: parent
              id: clock
            }
          }

          Item {
            id: menuContainer
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            implicitHeight: menu.implicitHeight
            implicitWidth: menu.implicitWidth
            visible: false
            Menu {
              id: menu
            }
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
          Text {
            anchors.centerIn: parent
            anchors.fill: parent
          }


          BatteryIcon {
            id: batIcon
            anchors.centerIn: parent
            anchors.fill: parent
            implicitHeight: 15
            implicitWidth: this.implicitHeight * (158.187 / 76.058)

            readonly property var batColors: [
              { max: 0.10, color: Theme.critical },
              { max: 0.20, color: Theme.error },
              { max: 2.0, color: Theme.text },
            ]

            level: UPower.displayDevice.percentage


            innerColor: UPower.displayDevice.state === UPowerDeviceState.Charging ? Theme.accent : batColors.find(t => this.level < t.max).color
            outerColor: Theme.textSecondary
          }
        }
      }
    }
  }
}
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs
import qs.Services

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
      WlrLayershell.namespace: "island"
      // the island needs the keyboard while it's open (launcher, escape); clicking anywhere else closes it
      WlrLayershell.keyboardFocus: widgetContainer.expanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      // Click-away to close: while any face is open, a screen-sized transparent catcher sits behind the island and closes it on a click.
      // Its input region is the whole screen minus the island, so the island itself stays clickable and, when nothing is open,
      // the window is hidden and blocks nothing. (Hyprland's focus grab was unreliable here and is not used.)
      PanelWindow {
        id: catcher
        screen: panelRoot.screen
        visible: IslandState.view !== ""
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "qs-catcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // island rectangle in this window's coordinates (it is centered at the top, 12px down)
        readonly property real holeW: widgetContainer.width
        readonly property real holeH: widgetContainer.height
        readonly property real holeX: (width - holeW) / 2

        mask: Region {
          x: 0
          y: 0
          width: catcher.width
          height: catcher.height
          Region {
            intersection: Intersection.Subtract
            x: catcher.holeX
            y: panelRoot.margins.top
            width: catcher.holeW
            height: catcher.holeH
          }
        }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onPressed: IslandState.close("click outside")
        }
      }

      color: "transparent"

      // Overlay twin: shows osd, notifications and track peeks above fullscreen windows. Only mapped while it has something to show.
      PanelWindow {
        id: overlayRoot
        screen: panelRoot.screen
        anchors {
          top: true
          left: true
          right: true
        }
        margins.top: 12
        exclusionMode: ExclusionMode.Ignore // sit at the very top, not below the main bar's reserved space
        implicitHeight: 560
        color: "transparent"
        visible: overlayIsland.opacity > 0.001

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "island-overlay"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {
          item: overlayIsland
        }

        Island {
          id: overlayIsland
          overlay: true
          screen: panelRoot.screen
          anchors.top: parent.top
          anchors.horizontalCenter: parent.horizontalCenter
        }
      }

      exclusiveZone: 40
      implicitHeight: 560

      mask: Region {
        item: widgetContainer

        Region { item: wifiContainer }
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

          property bool isMonFocused: Hyprland.monitorFor(panelRoot.screen)?.id === Hyprland.focusedMonitor?.id
          property real ws: Hyprland.monitorFor(panelRoot.screen)?.activeWorkspace?.id ?? 1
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
        Island {
          id: widgetContainer
          screen: panelRoot.screen
          anchors.top: parent.top
          anchors.horizontalCenter: parent.horizontalCenter
        }


        // Wi-Fi -----------------------------------------------------------------------------------------------------------
        Item {
          id: wifiContainer
          anchors.right: batContainer.left
          anchors.rightMargin: 14
          anchors.verticalCenter: parent.verticalCenter

          implicitWidth: wifiIcon.implicitWidth
          implicitHeight: wifiIcon.implicitHeight
          visible: Wifi.available

          WifiIcon {
            id: wifiIcon
            anchors.fill: parent
            level: Wifi.strength
            off: !Wifi.enabled || !Wifi.connected
          }

          MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            onClicked: IslandState.toggle("wifi", panelRoot.screen.name)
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
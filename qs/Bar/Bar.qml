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

      // Click-away to close. The grab is armed a moment after the island opens: activated while keyboard focus is still on
      // the previous window (the island's surface only gets it a few ms later), Hyprland treats it as already outside and
      // clears it at once, which closed the island right after the morph started. If it still clears early, re-arm it a few
      // times, then stop using it (escape and the keys still close the island).
      HyprlandFocusGrab {
        id: grab
        windows: [panelRoot]
        active: false
        property double armedAt: 0
        property int earlyClears: 0
        property bool broken: false

        onCleared: {
          const age = Date.now() - armedAt;
          IslandState.log("focus grab cleared " + age + "ms after arming");
          if (age < 400) {
            earlyClears++;
            if (earlyClears >= 3) { broken = true; IslandState.log("focus grab keeps clearing early, giving up on it"); }
            else armTimer.restart();
          } else {
            IslandState.close("click outside");
          }
        }
      }

      Timer {
        id: armTimer
        interval: 300
        onTriggered: {
          if (!widgetContainer.expanded || grab.broken) return;
          grab.armedAt = Date.now();
          grab.active = true;
          IslandState.log("focus grab armed");
        }
      }

      Connections {
        target: widgetContainer
        function onExpandedChanged() {
          if (widgetContainer.expanded) { grab.earlyClears = 0; armTimer.restart(); }
          else { armTimer.stop(); grab.active = false; }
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
import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs
import qs.Services

// Dynamic island. A single shape at the top center that morphs between faces:
//   clock (default) · track peek · osd · notification · overview · launcher · power · wifi · bluetooth
Rectangle {
  id: widgetContainer

  required property ShellScreen screen

  readonly property bool isFocusedScreen: (Hyprland.focusedMonitor?.name ?? screen.name) === screen.name
  readonly property bool expanded: IslandState.view !== "" && IslandState.screen === screen.name

  // Expanded views win, then transient ones (only on the focused monitor), then the clock
  state: expanded ? IslandState.view
       : isFocusedScreen && Osd.active ? "osd"
       : isFocusedScreen && Notifs.current ? "notification"
       : isFocusedScreen && Media.peeking ? "track"
       : "clock"

  implicitHeight: Theme.pillHeight
  implicitWidth: clockPage.implicitWidth
  radius: Math.min(this.height / 2, Theme.cardRadius)
  color: Qt.alpha(Theme.bg0, 0.9);
  clip: true

  states: [
    State {
      name: "clock"
      PropertyChanges {
        widgetContainer.implicitHeight: Theme.pillHeight
        widgetContainer.implicitWidth: clockPage.implicitWidth
      }
    },
    State {
      name: "track"
      PropertyChanges {
        widgetContainer.implicitHeight: Theme.pillHeight
        widgetContainer.implicitWidth: trackPage.implicitWidth
      }
    },
    State {
      name: "osd"
      PropertyChanges {
        widgetContainer.implicitHeight: Theme.pillHeight
        widgetContainer.implicitWidth: osdPage.implicitWidth
      }
    },
    State {
      name: "notification"
      PropertyChanges {
        widgetContainer.implicitHeight: notifPage.implicitHeight
        widgetContainer.implicitWidth: notifPage.implicitWidth
      }
    },
    State {
      name: "overview"
      PropertyChanges {
        widgetContainer.implicitHeight: menuPage.implicitHeight
        widgetContainer.implicitWidth: menuPage.implicitWidth
      }
    },
    State {
      name: "launcher"
      PropertyChanges {
        widgetContainer.implicitHeight: launcherPage.implicitHeight
        widgetContainer.implicitWidth: launcherPage.implicitWidth
      }
    },
    State {
      name: "wifi"
      PropertyChanges {
        widgetContainer.implicitHeight: wifiPage.implicitHeight
        widgetContainer.implicitWidth: wifiPage.implicitWidth
      }
    },
    State {
      name: "bluetooth"
      PropertyChanges {
        widgetContainer.implicitHeight: btPage.implicitHeight
        widgetContainer.implicitWidth: btPage.implicitWidth
      }
    },
    State {
      name: "power"
      PropertyChanges {
        widgetContainer.implicitHeight: powerPage.implicitHeight
        widgetContainer.implicitWidth: powerPage.implicitWidth
      }
    }
  ]

  // The morph: a slightly underdamped spring so the island settles with a little give
  Behavior on implicitWidth { SpringAnimation { spring: 4; damping: 0.38; epsilon: 0.3 } }
  Behavior on implicitHeight { SpringAnimation { spring: 4; damping: 0.42; epsilon: 0.3 } }

  // Click the pill to open the overview
  MouseArea {
    anchors.fill: parent
    enabled: widgetContainer.state === "clock" || widgetContainer.state === "track" || widgetContainer.state === "osd"
    onClicked: IslandState.toggle("overview", widgetContainer.screen.name)
    onWheel: event => {
      // scroll on the pill nudges the volume
      const audio = Osd.sink?.audio;
      if (!audio) return;
      audio.muted = false;
      audio.volume = Math.max(0, Math.min(1, audio.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05)));
    }
  }

  // Escape closes whatever is expanded
  Item {
    focus: widgetContainer.expanded && widgetContainer.state !== "launcher"
    Keys.onEscapePressed: IslandState.close()
  }

  // Clock ---------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: clockPage
    shown: widgetContainer.state === "clock"
    implicitHeight: Theme.pillHeight
    implicitWidth: clockRow.implicitWidth + Theme.pillHeight

    Row {
      id: clockRow
      anchors.centerIn: parent

      // album art slides in on the left while something plays
      Item {
        anchors.verticalCenter: parent.verticalCenter
        width: Media.playing ? 22 + 14 : 0
        height: 22
        clip: true
        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        CoverArt {
          width: 22
          height: 22
          radius: 11
          opacity: Media.playing ? 1 : 0
          source: Media.player?.trackArtUrl ?? ""
          Behavior on opacity { NumberAnimation { duration: 200 } }
        }
      }

      Item {
        id: clockContainer
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: Theme.pillHeight
        implicitWidth: clock.implicitWidth
        Clock {
          anchors.fill: parent
          id: clock
        }
      }

      // and the bars on the right
      Item {
        anchors.verticalCenter: parent.verticalCenter
        width: Media.playing ? 14 + 14 : 0
        height: 14
        clip: true
        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        EqBars {
          anchors.right: parent.right
          playing: Media.playing
          opacity: Media.playing ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: 200 } }
        }
      }
    }
  }

  // Track peek ----------------------------------------------------------------------------------------------------------
  IslandPage {
    id: trackPage
    shown: widgetContainer.state === "track"
    implicitHeight: Theme.pillHeight
    implicitWidth: trackView.implicitWidth + Theme.pillHeight
    TrackView {
      id: trackView
      anchors.centerIn: parent
    }
  }

  // Volume / brightness -------------------------------------------------------------------------------------------------
  IslandPage {
    id: osdPage
    shown: widgetContainer.state === "osd"
    implicitHeight: Theme.pillHeight
    implicitWidth: osdView.implicitWidth + Theme.pillHeight
    OsdView {
      id: osdView
      anchors.centerIn: parent
    }
  }

  // Notification --------------------------------------------------------------------------------------------------------
  IslandPage {
    id: notifPage
    shown: widgetContainer.state === "notification"
    implicitHeight: notifView.implicitHeight
    implicitWidth: notifView.implicitWidth
    NotifView {
      id: notifView
      anchors.fill: parent
      shown: notifPage.shown
    }
  }

  // Overview ------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: menuPage
    shown: widgetContainer.state === "overview"
    implicitHeight: menu.implicitHeight
    implicitWidth: 440
    Menu {
      id: menu
      anchors.fill: parent
      onOpenView: view => IslandState.open(view, widgetContainer.screen.name)
    }
  }

  // Launcher ------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: launcherPage
    shown: widgetContainer.state === "launcher"
    implicitHeight: launcher.implicitHeight
    implicitWidth: 420
    Launcher {
      id: launcher
      anchors.fill: parent
      active: launcherPage.shown
      onDone: IslandState.close()
    }
  }

  // Power ---------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: powerPage
    shown: widgetContainer.state === "power"
    implicitHeight: power.implicitHeight
    implicitWidth: power.implicitWidth
    PowerMenu {
      id: power
      anchors.fill: parent
      active: powerPage.shown
      onDone: IslandState.close()
    }
  }

  // Wi-Fi ---------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: wifiPage
    shown: widgetContainer.state === "wifi"
    implicitHeight: wifi.implicitHeight
    implicitWidth: 380
    WifiView {
      id: wifi
      anchors.fill: parent
      active: wifiPage.shown
      onDone: IslandState.close()
    }
  }

  // Bluetooth -----------------------------------------------------------------------------------------------------------
  IslandPage {
    id: btPage
    shown: widgetContainer.state === "bluetooth"
    implicitHeight: bluetooth.implicitHeight
    implicitWidth: 380
    BluetoothView {
      id: bluetooth
      anchors.fill: parent
      active: btPage.shown
      onDone: IslandState.close()
    }
  }
}

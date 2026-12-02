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

  // Two islands share each screen: the main one (Top layer) and an overlay twin that only ever shows the
  // passing faces (osd, notification, track), so those still appear over fullscreen windows.
  // They crossfade, so the handoff is invisible.
  property bool overlay: false

  readonly property bool isFocusedScreen: (Hyprland.focusedMonitor?.name ?? screen.name) === screen.name
  readonly property bool expanded: IslandState.view !== "" && IslandState.screen === screen.name

  // Transient faces only on the focused monitor, and never while a view is expanded
  readonly property string passing: expanded || !isFocusedScreen ? ""
       : Osd.active ? "osd"
       : Notifs.current ? "notification"
       : Media.peeking ? "track"
       : ""

  // The overlay twin only takes over while a fullscreen window covers the Top layer; otherwise the main island morphs itself.
  readonly property bool handoff: passing !== "" && HyprState.fullscreen

  // Expanded views win, then passing ones, then the clock. The overlay twin rests as an invisible clock-sized pill.
  state: overlay ? (handoff ? passing : "hidden")
       : expanded ? IslandState.view
       : passing !== "" && !HyprState.fullscreen ? passing
       : "clock"

  // Whichever twin isn't in use fades away
  opacity: overlay ? (handoff ? 1 : 0) : (handoff ? 0 : 1)
  Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  implicitHeight: Theme.pillHeight
  implicitWidth: clockPage.implicitWidth
  radius: Math.min(this.height / 2, Theme.cardRadius)
  clip: true

  // Beyond the small pill (notifications, overview, launcher...) the island turns more opaque and darker with a thin border,
  // so it stands apart from whatever is behind it. Hyprland blurs behind it (layer rule in hyprland/settings.nix, matched on the
  // namespace and on that higher alpha, so the small pill is left alone).
  readonly property bool big: state !== "clock" && state !== "hidden" && state !== "track" && state !== "osd"
  property real bigness: big ? 1 : 0
  Behavior on bigness { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  color: Qt.alpha(Qt.darker(Theme.bg0, 1 + 0.18 * bigness), 0.9 + 0.08 * bigness)
  border.width: 1
  border.color: Qt.alpha(Theme.muted, 0.38 * bigness)

  states: [
    State {
      name: "clock"
      PropertyChanges {
        widgetContainer.implicitHeight: Theme.pillHeight
        widgetContainer.implicitWidth: clockPage.implicitWidth
      }
    },
    State {
      name: "hidden"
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
      name: "themes"
      PropertyChanges {
        widgetContainer.implicitHeight: themesPage.implicitHeight
        widgetContainer.implicitWidth: themesPage.implicitWidth
      }
    },
    State {
      name: "center"
      PropertyChanges {
        widgetContainer.implicitHeight: centerPage.implicitHeight
        widgetContainer.implicitWidth: centerPage.implicitWidth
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

  // The morph: eased, so it stays smooth at any refresh rate (SpringAnimation steps at ~60Hz). It overshoots a touch when growing and just settles when shrinking.
  Behavior on implicitWidth { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
  Behavior on implicitHeight {
    NumberAnimation {
      duration: 380
      easing.type: widgetContainer.expanded ? Easing.OutBack : Easing.OutQuint
      easing.overshoot: 0.8
    }
  }

  // Click the pill to open the overview
  MouseArea {
    anchors.fill: parent
    enabled: widgetContainer.state === "clock" || widgetContainer.state === "track" || widgetContainer.state === "osd"
    onClicked: {
      // a red dot means a critical notification is tucked away: click to bring it back
      if (widgetContainer.state === "clock" && Notifs.criticalCollapsed) Notifs.expandCritical();
      else IslandState.toggle("overview", widgetContainer.screen.name);
    }
    property real wheelAcc: 0
    onWheel: event => {
      // scroll on the pill nudges the volume, 5% per notch (touchpads send lots of tiny events, so accumulate)
      const audio = Osd.sink?.audio;
      if (!audio) return;
      wheelAcc += event.angleDelta.y;
      const steps = Math.trunc(wheelAcc / 120);
      if (steps === 0) return;
      wheelAcc -= steps * 120;
      audio.muted = false;
      audio.volume = Math.max(0, Math.min(1, audio.volume + steps * 0.05));
    }
  }

  // Escape closes whatever is expanded
  Item {
    focus: widgetContainer.expanded && widgetContainer.state !== "launcher" && widgetContainer.state !== "power" && widgetContainer.state !== "themes"
    Keys.onEscapePressed: IslandState.close("escape")
  }

  // Clock ---------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: clockPage
    shown: widgetContainer.state === "clock"
    implicitHeight: Theme.pillHeight
    implicitWidth: clockRow.implicitWidth + Theme.pillHeight

    // Colin's clock, as is. Music shows up as the track peek and in the overview instead of reshaping this pill.
    Item {
      id: clockRow
      anchors.centerIn: parent
      implicitHeight: Theme.pillHeight
      implicitWidth: clock.implicitWidth
      Clock {
        anchors.fill: parent
        id: clock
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
      onDone: IslandState.close("view done")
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
      onDone: IslandState.close("view done")
    }
  }

  // Themes --------------------------------------------------------------------------------------------------------------
  IslandPage {
    id: themesPage
    shown: widgetContainer.state === "themes"
    implicitHeight: themeView.implicitHeight
    implicitWidth: themeView.editing ? 480 : 360
    ThemeView {
      id: themeView
      anchors.fill: parent
      active: themesPage.shown
      onDone: IslandState.close("view done")
    }
  }

  // Notification center -------------------------------------------------------------------------------------------------
  IslandPage {
    id: centerPage
    shown: widgetContainer.state === "center"
    implicitHeight: center.implicitHeight
    implicitWidth: 400
    NotificationCenter {
      id: center
      anchors.fill: parent
      active: centerPage.shown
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
      onDone: IslandState.close("view done")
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
      onDone: IslandState.close("view done")
    }
  }
}

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Overview: the island's "everything" state
ColumnLayout {
  id: menuRoot
  property string date: clock.date

  signal openView(string view)

  spacing: 16

  RowLayout {
    Layout.fillWidth: true

    Item {
      id: clockContainer
      implicitWidth: timeText.implicitWidth
      implicitHeight: timeText.implicitHeight + dateText.implicitHeight

      Layout.alignment: Qt.AlignLeft | Qt.AlignTop
      Layout.leftMargin: Theme.pad
      Layout.topMargin: 12
      Text {
        id: timeText; 
        text: Qt.formatDateTime(date, "h:mm AP"); 
        font.family: Theme.font; 
        font.pixelSize: 54; 
        font.weight: 400; 
        color: Theme.textSecondary;
      }
      Text { 
        id: dateText; 
        anchors.top: timeText.bottom
        anchors.left: timeText.left
        anchors.topMargin: -6
        anchors.leftMargin: 5
        text: Qt.formatDateTime(date, "ddd, MMM d"); 
        font.family: Theme.font; 
        font.pixelSize: 14; 
        font.weight: 300; 
        color: Theme.text;
      }
    }

    Item { Layout.fillWidth: true }

    MonthDots {
      Layout.alignment: Qt.AlignTop
      Layout.rightMargin: Theme.pad
      Layout.topMargin: 18
    }
  }

  MediaCard {
    visible: Media.player !== null
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad
    Layout.rightMargin: Theme.pad
  }

  // system stats: fill the space when nothing plays, shrink to one line under the media card when something does
  StatsView {
    compact: Media.player !== null
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad
    Layout.rightMargin: Theme.pad
    Layout.topMargin: compact ? -4 : 2
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad - 8
    Layout.rightMargin: Theme.pad - 8
    Layout.bottomMargin: 12
    spacing: 4

    IconButton {
      icon: Wifi.enabled ? "\u{F0928}" : "\u{F092B}" // 󰤨 󰤫
      iconColor: Wifi.enabled ? Theme.accent : Theme.muted
      onClicked: menuRoot.openView("wifi")
    }
    IconButton {
      icon: Bt.enabled ? (Bt.connected ? "\u{F00B1}" : "\u{F00AF}") : "\u{F00B2}" // 󰂱 󰂯 󰂲
      iconColor: Bt.enabled ? Theme.accent : Theme.muted
      onClicked: menuRoot.openView("bluetooth")
    }

    Item { Layout.fillWidth: true }

    IconButton {
      icon: "\u{F0349}" // 󰍉
      onClicked: menuRoot.openView("launcher")
    }
    IconButton {
      icon: "\u{F0425}" // 󰐥
      onClicked: menuRoot.openView("power")
    }
  }

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }
}

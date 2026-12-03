import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Media controls for the overview
RowLayout {
  id: root

  spacing: 14

  readonly property var player: Media.player
  readonly property real progress: player && player.length > 0 ? player.position / player.length : 0

  component MediaButton: Rectangle {
    id: btn
    property string icon
    property bool primary: false
    signal clicked()

    implicitWidth: primary ? 40 : 30
    implicitHeight: implicitWidth
    radius: implicitWidth / 2
    opacity: enabled ? 1 : 0.4
    color: primary ? (btnMouse.containsMouse ? Qt.lighter(Theme.bg2, 1.3) : Theme.bg2)
                   : (btnMouse.containsMouse ? Theme.bg2 : "transparent")
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Text {
      anchors.centerIn: parent
      text: btn.icon
      font.family: Theme.iconFont
      font.pixelSize: btn.primary ? 20 : 16
      color: btn.primary ? Theme.accent : Theme.textSecondary
    }

    MouseArea {
      id: btnMouse
      anchors.fill: parent
      hoverEnabled: true
      onClicked: btn.clicked()
    }
  }

  // Mpris doesn't push position updates, poll while we're on screen
  Timer {
    running: root.visible && Media.playing
    interval: 1000
    repeat: true
    onTriggered: root.player?.positionChanged()
  }

  CoverArt {
    implicitWidth: 64
    implicitHeight: 64
    radius: 14
    source: root.player?.trackArtUrl ?? ""
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 2

    Text {
      Layout.fillWidth: true
      elide: Text.ElideRight
      text: root.player?.trackTitle || "Nothing playing"
      font.family: Theme.font
      font.pixelSize: 14
      font.weight: 500
      color: Theme.text
    }

    Text {
      Layout.fillWidth: true
      elide: Text.ElideRight
      text: root.player?.trackArtist ?? ""
      font.family: Theme.font
      font.pixelSize: 12
      color: Theme.textSecondary
    }

    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: 8
      spacing: 10

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: 3
        radius: 1.5
        color: Theme.bg2
        Rectangle {
          width: parent.width * root.progress
          height: parent.height
          radius: parent.radius
          color: Theme.textSecondary
          Behavior on width { NumberAnimation { duration: 900 } }
        }
      }

      Text {
        visible: root.player?.lengthSupported ?? false
        text: Media.formatTime(root.player?.position ?? 0) + " / " + Media.formatTime(root.player?.length ?? 0)
        font.family: Theme.font
        font.pixelSize: 11
        font.features: { "tnum": 1 }
        color: Theme.muted
      }
    }
  }

  RowLayout {
    spacing: 4

    MediaButton {
      icon: "\u{F04AE}" // 󰒮
      enabled: root.player?.canGoPrevious ?? false
      onClicked: root.player.previous()
    }
    MediaButton {
      primary: true
      icon: Media.playing ? "\u{F03E4}" : "\u{F040A}" // 󰏤 󰐊
      onClicked: root.player?.togglePlaying()
    }
    MediaButton {
      icon: "\u{F04AD}" // 󰒭
      enabled: root.player?.canGoNext ?? false
      onClicked: root.player.next()
    }
  }
}

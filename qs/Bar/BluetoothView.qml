import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Bluetooth quick settings: toggle, what's connected, and the devices around
ColumnLayout {
  id: root

  property bool active: false
  readonly property int maxRows: 5

  signal done()

  function deviceGlyph(icon) {
    if (icon.includes("headset") || icon.includes("headphones")) return "\u{F02CB}"; // 󰋋
    if (icon.includes("audio")) return "\u{F04C3}";                                   // 󰓃 speaker
    if (icon.includes("keyboard")) return "\u{F030C}";                                // 󰌌
    if (icon.includes("mouse")) return "\u{F037D}";                                   // 󰍽
    if (icon.includes("phone")) return "\u{F011C}";                                   // 󰄜
    if (icon.includes("computer")) return "\u{F0322}";                                // 󰌢
    return "\u{F00AF}";                                                               // 󰂯
  }

  onActiveChanged: Bt.setScanning(active)

  spacing: 4

  // Header ----------------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 22
    Layout.rightMargin: 20
    Layout.topMargin: 14
    Layout.bottomMargin: 6
    spacing: 12

    Text {
      text: !Bt.enabled ? "\u{F00B2}" : Bt.connected ? "\u{F00B1}" : "\u{F00AF}" // 󰂲 󰂱 󰂯
      font.family: Theme.iconFont
      font.pixelSize: 20
      color: Bt.enabled ? Theme.accent : Theme.muted
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Text {
        text: "Bluetooth"
        font.family: Theme.font
        font.pixelSize: 14
        font.weight: 500
        color: Theme.text
      }
      Text {
        text: Bt.available ? Bt.summary : "No adapter"
        elide: Text.ElideRight
        Layout.fillWidth: true
        font.family: Theme.font
        font.pixelSize: 12
        color: Theme.textSecondary
      }
    }

    Toggle {
      visible: Bt.available
      checked: Bt.enabled
      onToggled: Bt.enabled = !Bt.enabled
    }
  }

  // Devices ---------------------------------------------------------------------------------------------------------
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    spacing: 2

    Repeater {
      model: Bt.devices.slice(0, root.maxRows)

      Rectangle {
        id: row
        required property var modelData

        Layout.fillWidth: true
        implicitHeight: 38
        radius: 14
        color: mouse.containsMouse ? Theme.bg2 : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 14
          anchors.rightMargin: 14
          spacing: 12

          Text {
            Layout.preferredWidth: 18
            horizontalAlignment: Text.AlignHCenter
            text: root.deviceGlyph(row.modelData.icon)
            font.family: Theme.iconFont
            font.pixelSize: 16
            color: row.modelData.connected ? Theme.accent : Theme.textSecondary
          }

          Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: row.modelData.name
            font.family: Theme.font
            font.pixelSize: 14
            font.weight: row.modelData.connected ? 500 : 400
            color: row.modelData.connected ? Theme.text : Theme.textSecondary
          }

          Text {
            visible: row.modelData.busy
            text: row.modelData.paired ? "Connecting…" : "Pairing…"
            font.family: Theme.font
            font.pixelSize: 11
            color: Theme.muted
          }

          Text {
            visible: !row.modelData.busy && row.modelData.connected && row.modelData.battery >= 0
            text: Math.round(row.modelData.battery * 100) + "%"
            font.family: Theme.font
            font.pixelSize: 12
            font.features: { "tnum": 1 }
            color: Theme.textSecondary
          }

          Text {
            visible: !row.modelData.busy && !row.modelData.paired
            text: "Pair"
            font.family: Theme.font
            font.pixelSize: 11
            color: Theme.muted
          }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          onClicked: Bt.toggle(row.modelData)
        }
      }
    }

    Text {
      visible: Bt.enabled && Bt.available && Bt.devices.length === 0
      Layout.alignment: Qt.AlignHCenter
      Layout.topMargin: 4
      Layout.bottomMargin: 6
      text: "Looking for devices…"
      font.family: Theme.font
      font.pixelSize: 13
      color: Theme.muted
    }
  }
}

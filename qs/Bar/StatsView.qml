import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// CPU / RAM / temperature / battery, each in its own accent. Full size when the overview has room (no media), a compact
// single line when the media card takes the space. Anything past its critical level turns love (critical).
RowLayout {
  id: root

  property bool compact: false

  readonly property var stats: [
    { label: "CPU",  icon: "\u{F0EE0}", value: Stats.cpu, text: Math.round(Stats.cpu * 100) + "%",
      color: Theme.iris, critical: Stats.cpu > 0.9, show: true },                                          // 󰻠
    { label: "RAM",  icon: "\u{F035B}", value: Stats.ram, text: Math.round(Stats.ram * 100) + "%",
      sub: Stats.ramUsedGiB.toFixed(1) + " GiB", color: Theme.accent, critical: Stats.ram > 0.9, show: true }, // 󰍛
    { label: "TEMP", icon: "\u{F050F}", value: Math.min(1, Math.max(0, (Stats.temp - 30) / 70)), text: Math.round(Stats.temp) + "°",
      color: Theme.error, critical: Stats.temp >= 85, show: Stats.temp >= 0 },                                // 󰔏
    { label: "BAT",  icon: Stats.charging ? "\u{F0084}" : "\u{F0079}", value: Stats.battery, text: Math.round(Stats.battery * 100) + "%",
      color: Theme.rose, critical: Stats.battery < 0.15 && !Stats.charging, show: Stats.battery >= 0 }       // 󰂄 󰁹
  ].filter(s => s.show)

  spacing: compact ? 14 : 18

  Repeater {
    model: root.stats

    ColumnLayout {
      id: stat
      required property var modelData
      readonly property color tone: modelData.critical ? Theme.critical : modelData.color

      Layout.fillWidth: true
      Layout.preferredWidth: 1 // equal columns
      spacing: root.compact ? 4 : 6

      RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
          text: stat.modelData.icon
          font.family: Theme.iconFont
          font.pixelSize: root.compact ? 13 : 14
          color: stat.tone
          Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }
        Text {
          visible: !root.compact
          text: stat.modelData.label
          font.family: Theme.font
          font.pixelSize: 10
          font.weight: 500
          font.letterSpacing: 0.6
          color: Theme.muted
        }
        Item { Layout.fillWidth: true }
        Text {
          text: stat.modelData.text
          font.family: Theme.font
          font.pixelSize: root.compact ? 12 : 15
          font.weight: 500
          font.features: { "tnum": 1 }
          color: stat.modelData.critical ? Theme.critical : Theme.text
          Behavior on font.pixelSize { NumberAnimation { duration: Theme.animMorph; easing.type: Easing.OutCubic } }
        }
      }

      // the bar
      Rectangle {
        Layout.fillWidth: true
        implicitHeight: root.compact ? 3 : 5
        radius: height / 2
        color: Qt.alpha(stat.tone, 0.16)
        Behavior on implicitHeight { NumberAnimation { duration: Theme.animMorph; easing.type: Easing.OutCubic } }

        Rectangle {
          height: parent.height
          radius: parent.radius
          width: Math.max(height, parent.width * Math.max(0, Math.min(1, stat.modelData.value)))
          color: stat.tone
          Behavior on width { NumberAnimation { duration: Theme.animMorph; easing.type: Easing.OutCubic } }
          Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }
      }

      Text {
        visible: !root.compact
        text: stat.modelData.sub ?? " "
        font.family: Theme.font
        font.pixelSize: 10
        color: Theme.muted
      }
    }
  }
}

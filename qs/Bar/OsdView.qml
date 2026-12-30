import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Volume / brightness level, shown in place of the clock
RowLayout {
  id: osd

  spacing: 12

  readonly property real level: Math.max(0, Math.min(1, Osd.value))
  readonly property string icon: {
    if (Osd.kind === "brightness") {
      return level > 0.66 ? "\u{F00E0}" : level > 0.33 ? "\u{F00DF}" : "\u{F00DE}"; // 󰃠 󰃟 󰃞
    }
    if (Osd.muted || level === 0) return "\u{F075F}"; // 󰝟
    return level > 0.66 ? "\u{F057E}" : level > 0.33 ? "\u{F0580}" : "\u{F057F}"; // 󰕾 󰖀 󰕿
  }

  Text {
    Layout.preferredWidth: 18
    horizontalAlignment: Text.AlignHCenter
    text: osd.icon
    font.family: Theme.iconFont
    font.pixelSize: 17
    color: Osd.muted ? Theme.muted : Theme.text
  }

  Rectangle {
    Layout.preferredWidth: 150
    implicitHeight: 4
    radius: 2
    color: Theme.bg2

    Rectangle {
      height: parent.height
      radius: parent.radius
      width: parent.width * osd.level
      color: Osd.muted ? Theme.muted : Theme.accent
      Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
    }
  }

  Text {
    Layout.preferredWidth: 30
    horizontalAlignment: Text.AlignRight
    text: Math.round(Osd.value * 100)
    font.family: Theme.font
    font.pixelSize: 14
    font.weight: 500
    font.features: { "tnum": 1 }
    color: Theme.textSecondary
  }
}

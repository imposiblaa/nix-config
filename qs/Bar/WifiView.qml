import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Wi-Fi quick settings: toggle, where we are, and the networks around
ColumnLayout {
  id: root

  property bool active: false
  property string promptFor: "" // name of the network we're asking a password for
  readonly property int maxRows: 5

  signal done()

  function glyph(strength) {
    return strength > 0.75 ? "\u{F0928}" : strength > 0.5 ? "\u{F0925}" : strength > 0.25 ? "\u{F0922}" : "\u{F091F}"; // 󰤨 󰤥 󰤢 󰤟
  }

  onActiveChanged: {
    promptFor = "";
    Wifi.setScanning(active);
  }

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
      text: !Wifi.enabled ? "\u{F092B}" : Wifi.connected ? root.glyph(Wifi.strength) : "\u{F092B}" // 󰤫
      font.family: Theme.iconFont
      font.pixelSize: 20
      color: Wifi.enabled ? Theme.accent : Theme.muted
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Text {
        text: "Wi-Fi"
        font.family: Theme.font
        font.pixelSize: 14
        font.weight: 500
        color: Theme.text
      }
      Text {
        text: !Wifi.available ? "No adapter"
            : !Wifi.enabled ? "Off"
            : Wifi.connecting ? "Connecting…"
            : Wifi.connected ? Wifi.ssid
            : "Not connected"
        font.family: Theme.font
        font.pixelSize: 12
        color: Theme.textSecondary
      }
    }

    Toggle {
      visible: Wifi.available
      checked: Wifi.enabled
      onToggled: Wifi.enabled = !Wifi.enabled
    }
  }

  // Networks --------------------------------------------------------------------------------------------------------
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    spacing: 2

    Repeater {
      model: Wifi.networks.slice(0, root.maxRows)

      ColumnLayout {
        id: item
        required property var modelData
        readonly property bool prompting: root.promptFor === modelData.name

        Layout.fillWidth: true
        spacing: 2

        Rectangle {
          Layout.fillWidth: true
          implicitHeight: 38
          radius: 14
          color: rowMouse.containsMouse || item.prompting ? Theme.bg2 : "transparent"
          Behavior on color { ColorAnimation { duration: Theme.animFast } }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12

            Text {
              Layout.preferredWidth: 18
              horizontalAlignment: Text.AlignHCenter
              text: root.glyph(item.modelData.strength)
              font.family: Theme.iconFont
              font.pixelSize: 16
              color: item.modelData.active ? Theme.accent : Theme.textSecondary
            }

            Text {
              Layout.fillWidth: true
              elide: Text.ElideRight
              text: item.modelData.name
              font.family: Theme.font
              font.pixelSize: 14
              font.weight: item.modelData.active ? 500 : 400
              color: item.modelData.active ? Theme.text : Theme.textSecondary
            }

            Text {
              visible: item.modelData.busy
              text: "Connecting…"
              font.family: Theme.font
              font.pixelSize: 11
              color: Theme.muted
            }

            Text {
              visible: !item.modelData.busy && item.modelData.active
              text: "\u{F012C}" // 󰄬 check
              font.family: Theme.iconFont
              font.pixelSize: 14
              color: Theme.accent
            }

            Text {
              visible: !item.modelData.busy && !item.modelData.active && item.modelData.secure
              text: "\u{F033E}" // 󰌾 lock
              font.family: Theme.iconFont
              font.pixelSize: 12
              color: Theme.muted
            }
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
              if (Wifi.needsPassword(item.modelData) && !item.modelData.active) {
                root.promptFor = item.prompting ? "" : item.modelData.name;
              } else {
                root.promptFor = "";
                Wifi.connect(item.modelData);
              }
            }
          }
        }

        // Password field, only when the network is new and secured
        Rectangle {
          visible: item.prompting
          Layout.fillWidth: true
          Layout.leftMargin: 44
          Layout.rightMargin: 6
          implicitHeight: 34
          radius: 12
          color: Qt.alpha(Theme.bg2, 0.6)

          TextInput {
            id: pass
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            font.family: Theme.font
            font.pixelSize: 13
            color: Theme.text
            selectionColor: Qt.alpha(Theme.accent, 0.4)
            clip: true
            focus: item.prompting
            onVisibleChanged: if (visible) { text = ""; forceActiveFocus(); }

            Text {
              visible: pass.text === ""
              anchors.verticalCenter: parent.verticalCenter
              text: "Password"
              font: pass.font
              color: Theme.muted
            }

            Keys.onPressed: event => {
              if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (text !== "") {
                  Wifi.connect(item.modelData, text);
                  root.promptFor = "";
                }
              } else if (event.key === Qt.Key_Escape) {
                root.promptFor = "";
              } else return;
              event.accepted = true;
            }
          }
        }
      }
    }

    Text {
      visible: Wifi.enabled && Wifi.available && Wifi.networks.length === 0
      Layout.alignment: Qt.AlignHCenter
      Layout.topMargin: 4
      Layout.bottomMargin: 6
      text: "Looking for networks…"
      font.family: Theme.font
      font.pixelSize: 13
      color: Theme.muted
    }
  }
}

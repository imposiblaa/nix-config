import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

// Lock / sleep / restart / shut down. The destructive ones want a second click.
ColumnLayout {
  id: root

  property bool active: false
  property string armed: "" // name of the action waiting for its confirming click

  signal done()

  readonly property var actions: [
    { name: "Lock",      icon: "\u{F033E}", confirm: false, cmd: ["hyprlock"] },               // 󰌾
    { name: "Sleep",     icon: "\u{F04B2}", confirm: false, cmd: ["systemctl", "suspend"] },  // 󰒲
    { name: "Log out",   icon: "\u{F0343}", confirm: true,  cmd: ["hyprctl", "dispatch", "exit"] }, // 󰍃
    { name: "Restart",   icon: "\u{F0709}", confirm: true,  cmd: ["systemctl", "reboot"] },   // 󰜉
    { name: "Shut down", icon: "\u{F0425}", confirm: true,  cmd: ["systemctl", "poweroff"] }, // 󰐥
  ]

  property string hovered: ""

  onActiveChanged: { armed = ""; hovered = ""; }

  Timer {
    id: disarm
    interval: 3000
    onTriggered: root.armed = ""
  }

  function run(action) {
    if (action.confirm && armed !== action.name) {
      armed = action.name;
      disarm.restart();
      return;
    }
    armed = "";
    done();
    Quickshell.execDetached(action.cmd);
  }

  spacing: 10

  RowLayout {
    Layout.alignment: Qt.AlignHCenter
    Layout.topMargin: 14
    Layout.leftMargin: 18
    Layout.rightMargin: 18
    spacing: 10

    Repeater {
      model: root.actions

      Rectangle {
        id: btn
        required property var modelData
        readonly property bool isArmed: root.armed === modelData.name

        implicitWidth: 46
        implicitHeight: 46
        radius: 23
        color: isArmed ? Theme.critical : mouse.containsMouse ? Theme.bg2 : Qt.alpha(Theme.bg2, 0.5)
        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
          anchors.centerIn: parent
          text: btn.modelData.icon
          font.family: Theme.iconFont
          font.pixelSize: 20
          color: btn.isArmed ? Theme.bg0 : Theme.text
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          onContainsMouseChanged: if (containsMouse) root.hovered = btn.modelData.name
          onClicked: root.run(btn.modelData)
        }
      }
    }
  }

  Text {
    Layout.alignment: Qt.AlignHCenter
    Layout.bottomMargin: 12
    text: root.armed !== "" ? "Click again to " + root.armed.toLowerCase()
        : root.hovered !== "" ? root.hovered
        : "Power"
    font.family: Theme.font
    font.pixelSize: 12
    color: root.armed !== "" ? Theme.critical : Theme.textSecondary
  }
}

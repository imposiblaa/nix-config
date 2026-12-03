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
    { name: "Log out",   icon: "\u{F0343}", confirm: true,  cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] }, // 󰍃
    { name: "Restart",   icon: "\u{F0709}", confirm: true,  cmd: ["systemctl", "reboot"] },   // 󰜉
    { name: "Shut down", icon: "\u{F0425}", confirm: true,  cmd: ["systemctl", "poweroff"] }, // 󰐥
  ]

  property int selected: 0 // button the keyboard is on, hover moves it too
  readonly property bool hasFocus: keys.activeFocus

  onActiveChanged: {
    armed = "";
    selected = 0;
    if (active) keys.forceActiveFocus();
  }

  // Left/right to move, enter to run (destructive ones ask twice), or a letter: l s o r p
  Item {
    id: keys
    Keys.onPressed: event => {
      const letters = { [Qt.Key_L]: 0, [Qt.Key_S]: 1, [Qt.Key_O]: 2, [Qt.Key_R]: 3, [Qt.Key_P]: 4 };
      const n = root.actions.length;
      if (event.key === Qt.Key_Left || event.key === Qt.Key_H) { root.selected = (root.selected + n - 1) % n; root.armed = ""; }
      else if (event.key === Qt.Key_Right) { root.selected = (root.selected + 1) % n; root.armed = ""; }
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.run(root.actions[root.selected]);
      else if (event.key === Qt.Key_Escape) root.done();
      else if (event.key in letters) { root.selected = letters[event.key]; root.run(root.actions[root.selected]); }
      else return;
      event.accepted = true;
    }
  }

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
        required property int index
        readonly property bool isArmed: root.armed === modelData.name

        implicitWidth: 46
        implicitHeight: 46
        radius: 23
        readonly property bool isSelected: root.selected === index
        color: isArmed ? Theme.critical : isSelected ? Theme.bg2 : Qt.alpha(Theme.bg2, 0.5)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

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
          onContainsMouseChanged: if (containsMouse) { root.selected = btn.index; root.armed = ""; }
          onClicked: root.run(btn.modelData)
        }
      }
    }
  }

  Text {
    Layout.alignment: Qt.AlignHCenter
    Layout.bottomMargin: 12
    text: root.armed !== "" ? "Click again to " + root.armed.toLowerCase()
        : root.actions[root.selected].name
    font.family: Theme.font
    font.pixelSize: 12
    color: root.armed !== "" ? Theme.critical : Theme.textSecondary
  }
}

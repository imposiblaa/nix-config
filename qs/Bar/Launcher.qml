import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs
import qs.Services

// App launcher. Type to filter, arrows to move, enter to launch, escape to close.
ColumnLayout {
  id: root

  property bool active: false
  property int selected: 0
  readonly property int maxResults: 6

  readonly property var results: {
    const q = search.text.trim().toLowerCase();
    const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay);
    if (q === "") return []; // just the search pill until you type

    const score = a => {
      const name = a.name.toLowerCase();
      if (name.startsWith(q)) return 0;
      if (name.split(/\s+/).some(w => w.startsWith(q))) return 1;
      if (name.includes(q)) return 2;
      const extra = [a.genericName, a.comment, ...a.keywords].join(" ").toLowerCase();
      return extra.includes(q) ? 3 : -1;
    };
    return apps
      .map(a => ({ app: a, score: score(a) }))
      .filter(r => r.score >= 0)
      .sort((x, y) => x.score - y.score || x.app.name.localeCompare(y.app.name))
      .slice(0, maxResults)
      .map(r => r.app);
  }

  signal done()

  function launch(app) {
    if (!app) return;
    // DesktopEntry.execute() ignores Terminal=true, so those (vim, btop, yazi...) get a terminal here
    if (app.runInTerminal) Quickshell.execDetached({ command: [Theme.terminal, "-e", ...app.command], workingDirectory: app.workingDirectory });
    else app.execute();
    done();
  }

  onActiveChanged: {
    search.text = "";
    selected = 0;
    if (active) search.forceActiveFocus();
  }
  onResultsChanged: selected = 0

  spacing: 6

  // Search field
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 20
    Layout.rightMargin: 20
    Layout.topMargin: 10
    Layout.bottomMargin: 4
    implicitHeight: 32
    spacing: 12

    Text {
      text: "\u{F0349}" // 󰍉
      font.family: Theme.iconFont
      font.pixelSize: 17
      color: Theme.muted
    }

    TextInput {
      id: search
      Layout.fillWidth: true
      font.family: Theme.font
      font.pixelSize: 16
      color: Theme.text
      selectionColor: Qt.alpha(Theme.accent, 0.4)
      clip: true

      Text {
        visible: search.text === ""
        text: "Search apps"
        font: search.font
        color: Theme.muted
      }

      Keys.onPressed: event => {
        if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))) {
          root.selected = Math.min(root.selected + 1, root.results.length - 1);
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
          root.selected = Math.max(root.selected - 1, 0);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.launch(root.results[root.selected]);
        } else if (event.key === Qt.Key_Escape) {
          root.done();
        } else return;
        event.accepted = true;
      }
    }
  }

  // Results
  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    spacing: 2

    Repeater {
      model: root.results

      Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool isSelected: index === root.selected

        Layout.fillWidth: true
        implicitHeight: 40
        radius: 14
        color: isSelected ? Theme.bg2 : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 12
          spacing: 12

          IconImage {
            implicitSize: 22
            source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
          }

          Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: row.modelData.name
            font.family: Theme.font
            font.pixelSize: 14
            color: row.isSelected ? Theme.text : Theme.textSecondary
          }

          Text {
            visible: row.isSelected
            text: "\u{F0311}" // 󰌑 return
            font.family: Theme.iconFont
            font.pixelSize: 14
            color: Theme.muted
          }
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          onEntered: root.selected = row.index
          onClicked: root.launch(row.modelData)
        }
      }
    }

    Text {
      visible: root.results.length === 0 && search.text.trim() !== ""
      Layout.alignment: Qt.AlignHCenter
      Layout.topMargin: 6
      Layout.bottomMargin: 6
      text: "No matches"
      font.family: Theme.font
      font.pixelSize: 13
      color: Theme.muted
    }
  }
}

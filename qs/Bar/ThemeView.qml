import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Theme picker. Move over a theme (mouse or arrows) to see the shell in it, click or enter to keep it, escape to go back.
ColumnLayout {
  id: root

  property bool active: false
  property int selected: 0
  property bool committed: false
  readonly property int maxRows: 7

  signal done()

  function indexOfCurrent() {
    return Math.max(0, Themes.themes.findIndex(t => t.id === Themes.current));
  }

  function choose(i) {
    selected = Math.max(0, Math.min(i, Themes.themes.length - 1));
    const t = Themes.themes[selected];
    if (t) Themes.preview(t.id);
    list.positionViewAtIndex(selected, ListView.Contain);
  }

  function commit() {
    const t = Themes.themes[selected];
    if (!t) return;
    committed = true;
    Themes.apply(t.id);
    done();
  }

  onActiveChanged: {
    if (active) {
      committed = false;
      Themes.refresh();
      selected = indexOfCurrent();
      keys.forceActiveFocus();
    } else if (!committed) {
      Themes.endPreview();
    }
  }
  Connections {
    target: Themes
    function onThemesChanged() { if (root.active) root.selected = root.indexOfCurrent() }
  }

  spacing: 4

  Item {
    id: keys
    Keys.onPressed: event => {
      if (event.key === Qt.Key_Down || event.key === Qt.Key_J) root.choose(root.selected + 1);
      else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) root.choose(root.selected - 1);
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.commit();
      else if (event.key === Qt.Key_Escape) root.done();
      else return;
      event.accepted = true;
    }
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad
    Layout.topMargin: 14
    Layout.bottomMargin: 4

    Text {
      Layout.fillWidth: true
      text: "Theme"
      font.family: Theme.font
      font.pixelSize: 14
      font.weight: 500
      color: Theme.text
    }
    Text {
      visible: Themes.loading
      text: "Generating…"
      font.family: Theme.font
      font.pixelSize: 11
      color: Theme.muted
    }
  }

  ListView {
    id: list
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    implicitHeight: Math.min(Themes.themes.length, root.maxRows) * 40
    model: Themes.themes
    clip: true
    spacing: 0
    boundsBehavior: Flickable.StopAtBounds
    interactive: Themes.themes.length > root.maxRows

    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index
      readonly property bool isSelected: index === root.selected
      readonly property bool isCurrent: modelData.id === Themes.current

      width: ListView.view.width
      height: 40
      radius: 14
      color: isSelected ? Theme.bg2 : "transparent"
      Behavior on color { ColorAnimation { duration: 100 } }

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 14
        spacing: 12

        // swatch: the theme's own background, with its accent, text and critical colors
        Rectangle {
          implicitWidth: 52
          implicitHeight: 24
          radius: 12
          color: row.modelData.colors.bg0
          border.width: 1
          border.color: Qt.alpha(row.modelData.colors.text, 0.18)

          Row {
            anchors.centerIn: parent
            spacing: 4
            Repeater {
              model: [row.modelData.colors.accent, row.modelData.colors.text, row.modelData.colors.critical]
              Rectangle {
                required property string modelData
                width: 10
                height: 10
                radius: 5
                color: modelData
              }
            }
          }
        }

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          text: row.modelData.name
          font.family: Theme.font
          font.pixelSize: 14
          font.weight: row.isCurrent ? 500 : 400
          color: row.isSelected || row.isCurrent ? Theme.text : Theme.textSecondary
        }

        Text {
          visible: row.modelData.source === "generated"
          text: "\u{F0068}" // 󰁨 magic wand-ish: generated from a wallpaper
          font.family: Theme.iconFont
          font.pixelSize: 13
          color: Theme.muted
        }

        Text {
          visible: row.isCurrent
          text: "\u{F012C}" // 󰄬
          font.family: Theme.iconFont
          font.pixelSize: 14
          color: Theme.accent
        }
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.choose(row.index)
        onClicked: { root.choose(row.index); root.commit(); }
      }
    }
  }
}

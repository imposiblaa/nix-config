import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Compact theme editor: a row of the theme's colors, pick one, then type a hex or drag H/S/L. The shell previews as you go.
// Save writes a file in the user's theme folder (built-in themes are copied, never edited), escape throws the changes away.
ColumnLayout {
  id: root

  property var theme: null        // resolved theme being edited
  property var draft: ({})        // role -> hex, edited
  property int selected: 6        // index into Themes.roles, starts on accent
  readonly property string role: Themes.roles[selected]
  readonly property color value: draft[role] ?? "#000000"

  signal finished(bool saved)

  readonly property var labels: ({
    bg0: "Background", bg1: "Surface", bg2: "Raised", text: "Text", textSecondary: "Secondary text", muted: "Muted",
    accent: "Accent", success: "Success", error: "Warning", critical: "Critical"
  })

  function begin(t) {
    theme = t;
    draft = Object.assign({}, t.colors);
    selected = 6;
    Themes.editing = true;
    hex.text = draft[role];
    hex.forceActiveFocus();
    selectTimer.restart();
  }

  function setColor(hexValue) {
    const d = Object.assign({}, draft);
    d[role] = hexValue;
    draft = d;
    Themes.paintColors(d); // live preview
  }

  function pick(i) {
    selected = (i + Themes.roles.length) % Themes.roles.length;
    hex.text = draft[role];
    hex.forceActiveFocus();
    selectTimer.restart();
  }

  function hsl(h, s, l) { return Qt.hsla(h, s, l, 1).toString() }

  function save() {
    // built-ins are copied into the user's folder as a new theme, your own files are overwritten
    const id = theme.own ? theme.id : theme.id + "-custom";
    const out = { name: theme.own ? theme.name : theme.name + " (custom)", mode: theme.mode, colors: draft };
    if (theme.wallpaper) out.wallpaper = theme.wallpaper;
    Themes.save(id, out, true);
    close(true);
  }

  function close(saved) {
    Themes.editing = false;
    if (!saved) Themes.paint(Themes.themes.find(t => t.id === Themes.current) ?? theme);
    finished(saved);
  }

  Connections {
    target: Themes
    function onPaletteReady(colors) {
      if (!root.theme) return;
      root.draft = Object.assign({}, root.draft, colors);
      Themes.paintColors(root.draft);
      hex.text = root.draft[root.role];
    }
  }

  spacing: 10

  // select the hex after the field has settled on the new value, so typing replaces it
  Timer { id: selectTimer; interval: 40; onTriggered: { hex.forceActiveFocus(); hex.selectAll(); } }

  Item {
    id: keys
    Keys.onPressed: event => {
      if (event.key === Qt.Key_Escape) root.close(false);
      else if (event.key === Qt.Key_Tab) root.pick(root.selected + 1);
      else if (event.key === Qt.Key_Backtab) root.pick(root.selected - 1);
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.save();
      else return;
      event.accepted = true;
    }
  }

  // Title -----------------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad
    Layout.topMargin: 14

    Text {
      Layout.fillWidth: true
      text: "Edit " + (root.theme?.name ?? "")
      elide: Text.ElideRight
      font.family: Theme.font
      font.pixelSize: 14
      font.weight: 500
      color: Theme.text
    }
    Text {
      text: root.theme?.own ? "saves over your file" : "saves as a copy"
      font.family: Theme.font
      font.pixelSize: 11
      color: Theme.muted
    }
  }

  // The colors ------------------------------------------------------------------------------------------------------
  Row {
    Layout.alignment: Qt.AlignHCenter
    spacing: 9

    Repeater {
      model: Themes.roles

      Rectangle {
        required property string modelData
        required property int index
        readonly property bool isSelected: root.selected === index
        width: 26
        height: 26
        radius: 13
        color: root.draft[modelData] ?? "#000"
        border.width: isSelected ? 2 : 1
        border.color: isSelected ? Theme.text : Qt.alpha(Theme.text, 0.2)
        scale: isSelected ? 1.12 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        MouseArea {
          anchors.fill: parent
          onClicked: root.pick(parent.index)
        }
      }
    }
  }

  // Label + hex -----------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad

    Text {
      Layout.fillWidth: true
      text: root.labels[root.role]
      font.family: Theme.font
      font.pixelSize: 13
      color: Theme.textSecondary
    }

    Rectangle {
      implicitWidth: 92
      implicitHeight: 28
      radius: 14
      color: Theme.bg2

      TextInput {
        id: hex
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        verticalAlignment: TextInput.AlignVCenter
        font.family: Theme.iconFont
        font.pixelSize: 13
        color: Theme.text
        selectionColor: Qt.alpha(Theme.accent, 0.4)
        selectByMouse: true
        validator: RegularExpressionValidator { regularExpression: /^#?[0-9a-fA-F]{0,6}$/ }
        onTextEdited: {
          const t = text.startsWith("#") ? text : "#" + text;
          if (/^#[0-9a-fA-F]{6}$/.test(t)) root.setColor(t.toLowerCase());
        }
        Keys.onEscapePressed: root.close(false)
        Keys.onTabPressed: root.pick(root.selected + 1)
        Keys.onBacktabPressed: root.pick(root.selected - 1)
        Keys.onReturnPressed: root.save()
        Keys.onEnterPressed: root.save()
      }
    }
  }

  // H / S / L sliders ------------------------------------------------------------------------------------------------
  component HslSlider: Item {
    id: sl
    property string label
    property real value: 0              // 0..1
    property var colorAt: t => "#000"  // color of the track at 0..1
    signal moved(real v)

    Layout.fillWidth: true
    implicitHeight: 22

    Text {
      width: 14
      anchors.verticalCenter: parent.verticalCenter
      text: sl.label
      font.family: Theme.font
      font.pixelSize: 11
      color: Theme.muted
    }

    Rectangle {
      id: track
      anchors.left: parent.left
      anchors.leftMargin: 24
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      height: 8
      radius: 4
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: sl.colorAt(0.0) }
        GradientStop { position: 0.17; color: sl.colorAt(0.17) }
        GradientStop { position: 0.33; color: sl.colorAt(0.33) }
        GradientStop { position: 0.5; color: sl.colorAt(0.5) }
        GradientStop { position: 0.67; color: sl.colorAt(0.67) }
        GradientStop { position: 0.83; color: sl.colorAt(0.83) }
        GradientStop { position: 1.0; color: sl.colorAt(1.0) }
      }

      Rectangle {
        x: Math.max(0, Math.min(1, sl.value)) * (track.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        radius: 7
        color: Theme.text
        border.width: 2
        border.color: Theme.bg0
      }

      MouseArea {
        anchors.fill: parent
        anchors.margins: -7
        function update(mouse) { sl.moved(Math.max(0, Math.min(1, (mouse.x - 7 - 7) / (track.width - 14)))) }
        onPressed: mouse => update(mouse)
        onPositionChanged: mouse => { if (pressed) update(mouse) }
      }
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad + 2
    spacing: 2

    HslSlider {
      label: "H"
      value: Math.max(0, root.value.hslHue)
      colorAt: t => root.hsl(Math.min(t, 0.9999), 0.7, 0.55)
      onMoved: v => root.setColor(root.hsl(v, root.value.hslSaturation, root.value.hslLightness))
    }
    HslSlider {
      label: "S"
      value: root.value.hslSaturation
      colorAt: t => root.hsl(Math.max(0, root.value.hslHue), t, root.value.hslLightness)
      onMoved: v => root.setColor(root.hsl(Math.max(0, root.value.hslHue), v, root.value.hslLightness))
    }
    HslSlider {
      label: "L"
      value: root.value.hslLightness
      colorAt: t => root.hsl(Math.max(0, root.value.hslHue), root.value.hslSaturation, t)
      onMoved: v => root.setColor(root.hsl(Math.max(0, root.value.hslHue), root.value.hslSaturation, v))
    }
  }

  // Actions ---------------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad - 6
    Layout.rightMargin: Theme.pad - 6
    Layout.bottomMargin: 12
    spacing: 4

    component Action: Rectangle {
      id: act
      property string label
      property bool primary: false
      signal clicked()
      implicitWidth: actText.implicitWidth + 24
      implicitHeight: 30
      radius: 15
      color: primary ? (actMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent) : actMouse.containsMouse ? Theme.bg2 : "transparent"
      Behavior on color { ColorAnimation { duration: 120 } }
      Text {
        id: actText
        anchors.centerIn: parent
        text: act.label
        font.family: Theme.font
        font.pixelSize: 12
        font.weight: act.primary ? 500 : 400
        color: act.primary ? Theme.bg0 : Theme.textSecondary
      }
      MouseArea { id: actMouse; anchors.fill: parent; hoverEnabled: true; onClicked: act.clicked() }
    }

    Action {
      visible: root.theme?.wallpaper != null
      label: "From wallpaper"
      onClicked: Themes.generatePalette(root.theme.wallpaper, root.theme.generator ?? "matugen", root.theme.mode)
    }
    Item { Layout.fillWidth: true }
    Action { label: "Discard"; onClicked: root.close(false) }
    Action { label: "Save"; primary: true; onClicked: root.save() }
  }
}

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
  property int selected: 9        // index into slots, starts on foam (accent)
  readonly property string role: slots[selected].role
  property string method: "tonal-spot"
  readonly property color value: draft[role] ?? "#000000"

  signal finished(bool saved)

  // Rosé Pine's names for the roles, in palette order, and what each one does in the shell
  readonly property var slots: [
    { role: "bg0",           name: "base",    use: "background of the island and bar" },
    { role: "bg1",           name: "surface", use: "cards and secondary surfaces" },
    { role: "bg2",           name: "overlay", use: "raised parts, hover, switches, sliders' tracks" },
    { role: "muted",         name: "muted",   use: "hints, dim icons, the clock's dot" },
    { role: "textSecondary", name: "subtle",  use: "secondary text, dates, labels" },
    { role: "text",          name: "text",    use: "primary text and the clock" },
    { role: "critical",      name: "love",    use: "critical notifications, red dot, destructive buttons" },
    { role: "error",         name: "gold",    use: "warnings, temperature stat" },
    { role: "success",       name: "pine",    use: "success, secondary accents" },
    { role: "accent",        name: "foam",    use: "the accent: toggles, today, active icons, RAM stat" },
    { role: "iris",          name: "iris",    use: "CPU stat" },
    { role: "rose",          name: "rose",    use: "battery stat" }
  ]

  // Suggestions from the wallpaper: how they're calculated
  readonly property var methods: [
    { id: "tonal-spot", label: "tonal" }, { id: "vibrant", label: "vibrant" }, { id: "expressive", label: "expressive" },
    { id: "fidelity", label: "fidelity" }, { id: "content", label: "content" },
    { id: "kmeans", label: "k-means" }, { id: "full", label: "full" }
  ]
  readonly property string wallpaper: theme?.wallpaper ?? Themes.themes.find(t => t.id === Themes.current)?.wallpaper ?? ""
  readonly property var suggestionRows: Themes.suggestions[wallpaper + "|" + method] ?? []
  onMethodChanged: if (wallpaper !== "") { Themes.suggestError = ""; Themes.suggest(wallpaper, method); }

  function begin(t) {
    theme = t;
    draft = Object.assign({ iris: Theme.iris.toString(), rose: Theme.rose.toString() }, t.colors);
    delete draft.ansi;
    selected = 9;
    Themes.editing = true;
    if (wallpaper !== "") Themes.suggest(wallpaper, method);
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
    selected = (i + slots.length) % slots.length;
    hex.text = draft[role];
    hex.forceActiveFocus();
    selectTimer.restart();
  }

  function hsl(h, s, l) { return Qt.hsla(h, s, l, 1).toString() }

  function save() {
    // built-ins are copied into the user's folder as a new theme, your own files are overwritten
    const id = theme.own ? theme.id : theme.id + "-custom";
    // a theme's exact terminal palette (rose-pine's matches Stylix) is kept as is
    const out = { name: theme.own ? theme.name : theme.name + " (custom)", mode: theme.mode,
                  colors: Object.assign({}, draft, theme.colors.ansi ? { ansi: theme.colors.ansi } : {}) };
    if (theme.wallpaper) out.wallpaper = theme.wallpaper;
    Themes.save(id, out, true);
    close(true);
  }

  function close(saved) {
    Themes.editing = false;
    if (!saved) Themes.paint(Themes.themes.find(t => t.id === Themes.current) ?? theme);
    finished(saved);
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

  // The colors, each with its Rosé Pine name ---------------------------------------------------------------------------
  Row {
    Layout.alignment: Qt.AlignHCenter
    spacing: 2

    Repeater {
      model: root.slots

      Item {
        required property var modelData
        required property int index
        readonly property bool isSelected: root.selected === index
        width: 34
        height: 46

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: 26
          height: 26
          radius: 13
          color: root.draft[parent.modelData.role] ?? "#000"
          border.width: parent.isSelected ? 2 : 1
          border.color: parent.isSelected ? Theme.text : Qt.alpha(Theme.text, 0.2)
          scale: parent.isSelected ? 1.12 : 1
          Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        }
        Text {
          anchors.bottom: parent.bottom
          anchors.horizontalCenter: parent.horizontalCenter
          text: parent.modelData.name
          font.family: Theme.font
          font.pixelSize: 10
          color: parent.isSelected ? Theme.text : Theme.muted
        }
        MouseArea { anchors.fill: parent; onClicked: root.pick(parent.index) }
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
      text: root.slots[root.selected].name + " \u2014 " + root.slots[root.selected].use
      elide: Text.ElideRight
      font.family: Theme.font
      font.pixelSize: 12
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

  // Suggestions from the wallpaper ----------------------------------------------------------------------------------------
  ColumnLayout {
    visible: root.wallpaper !== ""
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad + 2
    spacing: 6

    RowLayout {
      Layout.fillWidth: true
      spacing: 2

      Text {
        text: "Wallpaper"
        font.family: Theme.font
        font.pixelSize: 11
        color: Theme.muted
        Layout.rightMargin: 6
      }

      Repeater {
        model: root.methods

        Rectangle {
          required property var modelData
          readonly property bool isSelected: root.method === modelData.id
          implicitWidth: chipText.implicitWidth + 14
          implicitHeight: 22
          radius: 11
          color: isSelected ? Theme.bg2 : "transparent"
          Behavior on color { ColorAnimation { duration: Theme.animFast } }
          Text {
            id: chipText
            anchors.centerIn: parent
            text: parent.modelData.label
            font.family: Theme.font
            font.pixelSize: 11
            color: parent.isSelected ? Theme.text : Theme.textSecondary
          }
          MouseArea { anchors.fill: parent; onClicked: root.method = parent.modelData.id }
        }
      }
      Item { Layout.fillWidth: true }
    }

    Column {
      spacing: 5
      Repeater {
        model: root.suggestionRows

        Row {
          required property var modelData
          spacing: 5
          Repeater {
            model: parent.modelData

            Rectangle {
              required property string modelData
              width: 22
              height: 22
              radius: 7
              color: modelData
              border.width: sugMouse.containsMouse ? 2 : 1
              border.color: sugMouse.containsMouse ? Theme.text : Qt.alpha(Theme.text, 0.15)
              MouseArea {
                id: sugMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { root.setColor(parent.modelData); hex.text = parent.modelData; }
              }
            }
          }
        }
      }
      Text {
        visible: root.suggestionRows.length === 0
        width: 400
        wrapMode: Text.Wrap
        maximumLineCount: 4
        elide: Text.ElideRight
        text: Themes.suggestError !== "" ? Themes.suggestError : "Generating…"
        font.family: Theme.font
        font.pixelSize: 11
        color: Themes.suggestError !== "" ? Theme.critical : Theme.muted
      }
    }
  }

  // Actions ---------------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad - 6
    Layout.rightMargin: Theme.pad - 6
    Layout.bottomMargin: 12
    Layout.topMargin: 2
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
      Behavior on color { ColorAnimation { duration: Theme.animFast } }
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

    Item { Layout.fillWidth: true }
    Action { label: "Discard"; onClicked: root.close(false) }
    Action { label: "Save"; primary: true; onClicked: root.save() }
  }
}

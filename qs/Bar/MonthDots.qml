import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

// Where we are in the month, as dots. Same language as the workspace dots:
// days gone are filled, today is the big accent one, days ahead are faint.
// Hover it and the dots turn into day numbers under weekday headers; move away and they settle back.
ColumnLayout {
  id: root

  property date date: clock.date
  readonly property int year: date.getFullYear()
  readonly property int month: date.getMonth()
  readonly property int today: date.getDate()
  readonly property int daysInMonth: new Date(year, month + 1, 0).getDate()
  readonly property int firstWeekday: new Date(year, month, 1).getDay() // 0 = Sunday

  spacing: 8

  // 0 = dots, 1 = numbers
  property real reveal: hover.hovered ? 1 : 0
  Behavior on reveal { NumberAnimation { duration: Theme.animMorph; easing.type: Easing.OutCubic } }

  HoverHandler { id: hover }

  SystemClock {
    id: clock
    precision: SystemClock.Hours
  }

  Text {
    Layout.alignment: Qt.AlignRight
    text: Qt.formatDateTime(root.date, "MMMM")
    font.family: Theme.font
    font.pixelSize: 12
    font.weight: 400
    color: Theme.muted
  }

  // weekday headers, the space is always reserved so nothing moves when they fade in
  Row {
    Layout.alignment: Qt.AlignRight
    Layout.bottomMargin: -4
    spacing: 7
    opacity: root.reveal

    Repeater {
      model: ["S", "M", "T", "W", "T", "F", "S"]
      Text {
        required property string modelData
        required property int index
        width: 10
        horizontalAlignment: Text.AlignHCenter
        text: modelData
        font.family: Theme.font
        font.pixelSize: 9
        font.weight: 500
        color: index === 0 || index === 6 ? Theme.muted : Theme.textSecondary
      }
    }
  }

  Grid {
    Layout.alignment: Qt.AlignRight
    columns: 7
    columnSpacing: 7
    rowSpacing: 7

    Repeater {
      model: root.firstWeekday + root.daysInMonth

      Item {
        required property int index
        readonly property int day: index - root.firstWeekday + 1

        implicitWidth: 10
        implicitHeight: 10

        readonly property bool isToday: day === root.today
        readonly property color tone: isToday ? Theme.accent
            : day < root.today ? Qt.alpha(Theme.textSecondary, 0.55)
            : Qt.alpha(Theme.muted, 0.35)

        // the dot, which gives way to the number
        Rectangle {
          visible: parent.day > 0
          anchors.centerIn: parent
          readonly property real dotRadius: (parent.isToday ? 5 : 3) + root.reveal * (parent.isToday ? 3 : -1)
          implicitWidth: dotRadius * 2
          implicitHeight: dotRadius * 2
          radius: dotRadius
          // today keeps a soft disc behind its number, the rest vanish
          opacity: parent.isToday ? 1 : 1 - root.reveal
          color: parent.isToday ? Qt.alpha(Theme.accent, 1 - root.reveal * 0.82) : parent.tone
        }

        Text {
          visible: parent.day > 0
          anchors.centerIn: parent
          text: parent.day
          opacity: root.reveal
          font.family: Theme.font
          font.pixelSize: 9
          font.weight: parent.isToday ? 700 : 500
          font.features: { "tnum": 1 }
          color: parent.isToday ? Theme.accent : parent.day < root.today ? Theme.textSecondary : Theme.muted
        }
      }
    }
  }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs

// Where we are in the month, as dots. Same language as the workspace dots:
// days gone are filled, today is the big accent one, days ahead are faint.
ColumnLayout {
  id: root

  property date date: clock.date
  readonly property int year: date.getFullYear()
  readonly property int month: date.getMonth()
  readonly property int today: date.getDate()
  readonly property int daysInMonth: new Date(year, month + 1, 0).getDate()
  readonly property int firstWeekday: new Date(year, month, 1).getDay() // 0 = Sunday

  spacing: 8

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

        Rectangle {
          visible: parent.day > 0
          anchors.centerIn: parent
          readonly property bool isToday: parent.day === root.today
          readonly property real dotRadius: isToday ? 5 : 3
          implicitWidth: dotRadius * 2
          implicitHeight: dotRadius * 2
          radius: dotRadius
          color: isToday ? Theme.accent
               : parent.day < root.today ? Qt.alpha(Theme.textSecondary, 0.55)
               : Qt.alpha(Theme.muted, 0.35)
        }
      }
    }
  }
}

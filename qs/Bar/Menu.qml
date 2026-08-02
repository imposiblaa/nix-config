import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs

ColumnLayout {
  property string date: clock.date
  anchors.fill: parent
  
  RowLayout {

    Item {
      id: clockContainer
      implicitWidth: timeText.implicitWidth
      implicitHeight: timeText.implicitHeight

      Layout.alignment: Qt.AlignLeft
      Layout.leftMargin: 24
      Layout.topMargin: 12
      Text {
        id: timeText; 
        text: Qt.formatDateTime(date, "h:mm AP"); 
        font.family: Theme.font; 
        font.pixelSize: 54; 
        font.weight: 400; 
        color: Theme.textSecondary;
      }
      Text { 
        id: dateText; 
        anchors.top: timeText.bottom
        anchors.left: timeText.left
        anchors.topMargin: -6
        anchors.leftMargin: 5
        text: Qt.formatDateTime(date, "ddd, MMM d"); 
        font.family: Theme.font; 
        font.pixelSize: 14; 
        font.weight: 300; 
        color: Theme.text;
      }
    }


  }

  Rectangle {
    implicitHeight: 40
    implicitWidth: 400
    color: "transparent"
  }

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }
}
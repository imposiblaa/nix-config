import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

RowLayout {
  id: clockRow
  anchors.centerIn: parent; 
  spacing: 15

  property string date: clock.date

  Text { 
    id: dateText; 
    text: Qt.formatDateTime(date, "ddd, MMM d"); 
    font.family: Theme.font; 
    font.pixelSize: 14; 
    font.weight: 400; 
    color: Theme.text;
  }

  Text { 
    text: "•"; 
    font.pixelSize: 12; 
    // red while a critical notification is waiting
    color: Notifs.criticalPending ? Theme.critical : Theme.muted;
    Behavior on color { ColorAnimation { duration: Theme.animFade } }
  }

  Text {
    id: timeText; 
    text: Qt.formatDateTime(date, "h:mm AP"); 
    font.family: Theme.font; 
    font.pixelSize: 16; 
    font.weight: 500; 
    color: Theme.textSecondary;
  }

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }
}
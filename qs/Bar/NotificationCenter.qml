import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// Notification center: everything that came in, grouped by app. Hover a row to dismiss it, clear all up top.
ColumnLayout {
  id: root

  property bool active: false
  readonly property real maxListHeight: 380

  // [{ app, items: [...] }], apps ordered by their newest notification (history is newest first)
  readonly property var groups: {
    const order = [];
    const byApp = {};
    for (const h of Notifs.history) {
      if (!byApp[h.appName]) { byApp[h.appName] = { app: h.appName, items: [] }; order.push(byApp[h.appName]); }
      byApp[h.appName].items.push(h);
    }
    return order;
  }

  function ago(ms) {
    const s = Math.max(0, (Date.now() - ms) / 1000);
    if (s < 60) return "now";
    if (s < 3600) return Math.floor(s / 60) + "m";
    if (s < 86400) return Math.floor(s / 3600) + "h";
    return Math.floor(s / 86400) + "d";
  }

  // the "ago" labels are computed on open, not live
  property real stamp: Date.now()
  onActiveChanged: if (active) stamp = Date.now()

  spacing: 4

  // Header ----------------------------------------------------------------------------------------------------------
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Theme.pad + 2
    Layout.rightMargin: Theme.pad - 6
    Layout.topMargin: 14
    Layout.bottomMargin: 4

    Text {
      Layout.fillWidth: true
      text: "Notifications"
      font.family: Theme.font
      font.pixelSize: 14
      font.weight: 500
      color: Theme.text
    }

    Rectangle {
      visible: Notifs.history.length > 0
      implicitWidth: clearText.implicitWidth + 20
      implicitHeight: 26
      radius: 13
      color: clearMouse.containsMouse ? Theme.bg2 : "transparent"
      Behavior on color { ColorAnimation { duration: Theme.animFast } }

      Text {
        id: clearText
        anchors.centerIn: parent
        text: "Clear all"
        font.family: Theme.font
        font.pixelSize: 12
        color: Theme.textSecondary
      }
      MouseArea {
        id: clearMouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: Notifs.clearHistory()
      }
    }
  }

  // Empty -----------------------------------------------------------------------------------------------------------
  Text {
    visible: Notifs.history.length === 0
    Layout.alignment: Qt.AlignHCenter
    Layout.topMargin: 10
    Layout.bottomMargin: 22
    text: "You're all caught up"
    font.family: Theme.font
    font.pixelSize: 13
    color: Theme.muted
  }

  // List ------------------------------------------------------------------------------------------------------------
  Flickable {
    id: flick
    visible: Notifs.history.length > 0
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    implicitHeight: Math.min(list.implicitHeight, root.maxListHeight)
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // the view is a Rectangle with square clipping: fade the edges so scrolled rows don't hard-cut
    ColumnLayout {
      id: list
      width: flick.width
      spacing: 2

      Repeater {
        model: root.groups

        ColumnLayout {
          id: group
          required property var modelData
          Layout.fillWidth: true
          spacing: 0

          Text {
            Layout.leftMargin: 14
            Layout.topMargin: 8
            Layout.bottomMargin: 2
            text: group.modelData.app
            font.family: Theme.font
            font.pixelSize: 11
            font.weight: 500
            font.letterSpacing: 0.4
            color: Theme.muted
          }

          Repeater {
            model: group.modelData.items

            Rectangle {
              id: row
              required property var modelData
              Layout.fillWidth: true
              implicitHeight: rowLayout.implicitHeight + 16
              radius: 14
              color: rowMouse.containsMouse ? Theme.bg2 : "transparent"
              Behavior on color { ColorAnimation { duration: Theme.animFast } }

              // critical ones carry a red edge
              Rectangle {
                visible: row.modelData.critical
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: parent.height - 20
                radius: 1.5
                color: Theme.critical
              }

              RowLayout {
                id: rowLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 12

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 1

                  RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                      Layout.fillWidth: true
                      elide: Text.ElideRight
                      text: row.modelData.summary
                      font.family: Theme.font
                      font.pixelSize: 13
                      font.weight: 500
                      color: row.modelData.critical ? Theme.critical : Theme.text
                    }
                    Text {
                      text: root.ago(row.modelData.time)
                      property real tick: root.stamp
                      font.family: Theme.font
                      font.pixelSize: 11
                      color: Theme.muted
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: row.modelData.body
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: 12
                    color: Theme.textSecondary
                  }
                }

                // dismiss, only while hovering
                Text {
                  Layout.alignment: Qt.AlignTop
                  text: "\u{F0156}" // 󰅖
                  font.family: Theme.iconFont
                  font.pixelSize: 14
                  color: closeMouse.containsMouse ? Theme.text : Theme.muted
                  opacity: rowMouse.containsMouse ? 1 : 0
                  Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                  MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    onClicked: Notifs.removeHistory(row.modelData.id)
                  }
                }
              }

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
              }
            }
          }
        }
      }
    }
  }
}

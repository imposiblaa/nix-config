import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs
import qs.Services

// The current notification popup. Click runs the default action (or dismisses), right click dismisses.
Item {
  id: root

  property bool shown: false
  readonly property Notification notif: Notifs.current
  readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
  readonly property var buttons: (notif?.actions ?? []).filter(a => a.identifier !== "default")

  readonly property string imageSource: {
    if (!notif) return "";
    if (notif.image) return notif.image;
    const icon = notif.appIcon;
    if (!icon) return "";
    if (icon.startsWith("/") || icon.includes("://")) return icon;
    return Quickshell.iconPath(icon, true);
  }

  implicitWidth: 400
  implicitHeight: layout.implicitHeight + 28

  // Time left on the popup, doubles as the expiry timer. Hovering holds it.
  property real remaining: 1
  NumberAnimation {
    id: countdown
    target: root
    property: "remaining"
    from: 1
    to: 0
    duration: Notifs.timeout
    paused: running && hover.hovered
    onFinished: {
      // critical ones tuck into the clock's dot rather than vanishing
      if (root.critical) Notifs.collapse(root.notif);
      else root.notif?.expire();
    }
  }

  function restartCountdown() {
    countdown.stop();
    remaining = 1;
    if (shown && notif && Notifs.timeout > 0) countdown.start();
  }
  onNotifChanged: restartCountdown()

  // apps can replace a notification in place (progress, now playing), give the update a fresh timer
  Connections {
    target: root.notif
    function onSummaryChanged() { root.restartCountdown() }
    function onBodyChanged() { root.restartCountdown() }
  }

  // hover is tracked on the whole card, action buttons included
  HoverHandler { id: hover }
  onShownChanged: restartCountdown()

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: event => {
      if (!root.notif) return;
      const def = root.notif.actions.find(a => a.identifier === "default");
      if (event.button === Qt.LeftButton && def) def.invoke();
      else if (event.button === Qt.MiddleButton) Notifs.clear();
      else root.notif.dismiss();
    }
  }

  ColumnLayout {
    id: layout
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: 14
    anchors.leftMargin: 16
    anchors.rightMargin: 18
    spacing: 10

    RowLayout {
      spacing: 14
      Layout.fillWidth: true

      ClippingRectangle {
        implicitWidth: 38
        implicitHeight: 38
        Layout.alignment: Qt.AlignTop
        radius: 12
        color: Theme.bg2

        Text {
          anchors.centerIn: parent
          visible: img.status !== Image.Ready
          text: "\u{F009A}" // 󰂚 bell
          font.family: Theme.iconFont
          font.pixelSize: 18
          color: root.critical ? Theme.critical : Theme.accent
        }

        Image {
          id: img
          anchors.fill: parent
          source: root.imageSource
          fillMode: Image.PreserveAspectCrop
          sourceSize.width: 76
          sourceSize.height: 76
          asynchronous: true
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.notif?.summary ?? ""
            font.family: Theme.font
            font.pixelSize: 14
            font.weight: 500
            color: root.critical ? Theme.critical : Theme.text
          }

          Text {
            text: root.notif?.appName ?? ""
            visible: text !== ""
            font.family: Theme.font
            font.pixelSize: 11
            color: Theme.muted
          }

          // more waiting behind this one
          Rectangle {
            visible: Notifs.pending > 0
            implicitWidth: pendingText.implicitWidth + 12
            implicitHeight: 18
            radius: 9
            color: Theme.bg2
            Text {
              id: pendingText
              anchors.centerIn: parent
              text: "+" + Notifs.pending
              font.family: Theme.font
              font.pixelSize: 11
              color: Theme.textSecondary
            }
          }
        }

        Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: root.notif?.body ?? ""
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          maximumLineCount: 3
          elide: Text.ElideRight
          font.family: Theme.font
          font.pixelSize: 12
          lineHeight: 1.1
          color: Theme.textSecondary
        }
      }
    }

    // Action buttons, only when the app gave some
    RowLayout {
      visible: root.buttons.length > 0
      Layout.fillWidth: true
      Layout.leftMargin: 52
      spacing: 6

      Repeater {
        model: root.buttons
        Rectangle {
          required property NotificationAction modelData
          Layout.fillWidth: true
          implicitHeight: 28
          radius: 14
          color: actionMouse.containsMouse ? Theme.bg2 : Qt.alpha(Theme.bg2, 0.6)
          Behavior on color { ColorAnimation { duration: Theme.animFast } }

          Text {
            anchors.centerIn: parent
            text: parent.modelData.text
            font.family: Theme.font
            font.pixelSize: 12
            color: Theme.text
          }

          MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: parent.modelData.invoke()
          }
        }
      }
    }
  }

  // hairline countdown along the bottom edge
  Rectangle {
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 6
    anchors.horizontalCenter: parent.horizontalCenter
    visible: Notifs.timeout > 0
    width: (parent.width - 48) * root.remaining
    height: 2
    radius: 1
    color: Qt.alpha(Theme.accent, 0.35)
  }
}

import QtQuick
import Quickshell.Widgets
import qs

// Album art with a muted fallback when the player gives none
ClippingRectangle {
  id: art

  property string source: ""

  color: Theme.bg2

  Text {
    anchors.centerIn: parent
    visible: img.status !== Image.Ready
    text: "\u{F0388}" // 󰎈 music note
    font.family: Theme.iconFont
    font.pixelSize: art.height * 0.5
    color: Theme.muted
  }

  Image {
    id: img
    anchors.fill: parent
    source: art.source
    fillMode: Image.PreserveAspectCrop
    sourceSize.width: art.width * 2
    sourceSize.height: art.height * 2
    asynchronous: true
    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animFade } }
  }
}

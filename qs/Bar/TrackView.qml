import QtQuick
import QtQuick.Layouts
import qs
import qs.Services

// "Now playing" peek when the song changes. Same rhythm as the clock: primary • secondary
RowLayout {
  spacing: 12

  CoverArt {
    implicitWidth: 24
    implicitHeight: 24
    radius: 7
    source: Media.player?.trackArtUrl ?? ""
  }

  Text {
    Layout.maximumWidth: 240
    elide: Text.ElideRight
    text: Media.player?.trackTitle || "Unknown"
    font.family: Theme.font
    font.pixelSize: 14
    font.weight: 500
    color: Theme.text
  }

  Text {
    visible: artist.text !== ""
    text: "•"
    font.pixelSize: 12
    color: Theme.muted
  }

  Text {
    id: artist
    Layout.maximumWidth: 160
    elide: Text.ElideRight
    text: Media.player?.trackArtist ?? ""
    font.family: Theme.font
    font.pixelSize: 14
    color: Theme.textSecondary
  }

  EqBars {
    Layout.leftMargin: 2
    playing: Media.playing
  }
}

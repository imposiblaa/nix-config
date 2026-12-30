pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
  id: root

  // Prefer whatever is playing, otherwise the first player around
  // Prefer whatever is playing; when it pauses, stay on it rather than jumping to some other idle player
  property MprisPlayer lastActive: null
  readonly property MprisPlayer player: {
    const players = Mpris.players.values;
    return players.find(p => p.isPlaying) ?? (players.includes(lastActive) ? lastActive : null) ?? players[0] ?? null;
  }
  readonly property bool playing: player?.isPlaying ?? false
  onPlayerChanged: if (playing) lastActive = player
  onPlayingChanged: if (playing) lastActive = player

  // Briefly true when the track changes, so the island can peek the new song
  property bool peeking: false

  Connections {
    target: root.player
    function onPostTrackChanged() {
      if (!root.player.isPlaying || !armTimer.armed) return;
      root.peeking = true;
      peekTimer.restart();
    }
  }

  Timer {
    id: peekTimer
    interval: 3000
    onTriggered: root.peeking = false
  }

  // Don't peek for whatever was already playing when the shell started
  Timer {
    id: armTimer
    property bool armed: false
    interval: 2000
    running: true
    onTriggered: armed = true
  }

  function formatTime(seconds) {
    const s = Math.max(0, Math.floor(seconds));
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
  }
}

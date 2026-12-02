pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Volume + brightness on-screen display state.
// Volume is picked up from pipewire directly, so any tool (wpctl, pavucontrol, media keys) triggers it.
// Brightness goes through `qs ipc call brightness up|down` so the island knows when it changed.
Singleton {
  id: root

  property string kind: "volume" // "volume" | "brightness"
  property real value: 0
  property bool muted: false
  property bool active: false

  function show(k, v, m) {
    kind = k;
    value = v;
    muted = m ?? false;
    active = true;
    hideTimer.restart();
  }

  Timer {
    id: hideTimer
    interval: 1500
    onTriggered: root.active = false
  }

  // Volume ----------------------------------------------------------------------------------------------------------
  readonly property PwNode sink: Pipewire.defaultAudioSink

  PwObjectTracker {
    objects: [root.sink]
  }

  // Pipewire reports initial values as changes when a sink is (re)bound, don't flash the osd for those.
  property bool armed: false
  onSinkChanged: { armed = false; armTimer.restart(); }
  Timer {
    id: armTimer
    interval: 1000
    running: true
    onTriggered: root.armed = true
  }

  Connections {
    target: root.sink?.audio ?? null
    function onVolumesChanged() { root.showVolume() }
    function onMutedChanged() { root.showVolume() }
  }

  function showVolume() {
    if (!armed || !sink?.audio) return;
    show("volume", sink.audio.volume, sink.audio.muted);
  }

  // Brightness ------------------------------------------------------------------------------------------------------
  IpcHandler {
    target: "brightness"
    function up(): void { root.setBrightness("5%+") }
    function down(): void { root.setBrightness("5%-") }
    function set(value: string): void { root.setBrightness(value) }
  }

  function setBrightness(arg) {
    brightnessProc.exec(["brightnessctl", "-m", "-n", "1", "set", arg]);
  }

  Process {
    id: brightnessProc
    // machine readable output: device,class,current,percent,max
    stdout: StdioCollector {
      onStreamFinished: {
        const parts = this.text.trim().split(",");
        if (parts.length < 5) return;
        root.show("brightness", Number(parts[2]) / Number(parts[4]));
      }
    }
  }
}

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
  // The binds run brightnessctl themselves (inside the login session, which is what lets logind grant write access to the backlight)
  // and then call `qs ipc call brightness poke`. The level shown is always read back from the hardware, so the OSD
  // can't claim a value that didn't actually change. External changes (hypridle dimming, firmware keys) show up too, via the sysfs file.
  property string backlight: ""   // e.g. intel_backlight
  property real maxBrightness: 0
  property real brightnessValue: -1

  Component.onCompleted: readProc.exec(["brightnessctl", "-m"])

  IpcHandler {
    target: "brightness"
    function poke(): void { readProc.exec(["brightnessctl", "-m"]) }
    function up(): void { root.setBrightness("5%+") }
    function down(): void { root.setBrightness("5%-") }
    function set(value: string): void { root.setBrightness(value) }
  }

  // Set it from the shell itself (needs write access: the video group + udev rules, see nixos/configuration.nix), then read it back
  function setBrightness(arg) {
    setProc.exec(["brightnessctl", "-m", "set", arg]);
  }

  Process {
    id: setProc
    stdout: StdioCollector { onStreamFinished: root.applyBrightness(this.text, true) }
    stderr: StdioCollector {
      onStreamFinished: {
        if (this.text.trim() !== "") {
          console.warn("brightnessctl: " + this.text.trim());
          IslandState.log("brightnessctl set failed: " + this.text.trim());
        }
      }
    }
  }

  Process {
    id: readProc
    stdout: StdioCollector { onStreamFinished: root.applyBrightness(this.text, root.brightnessValue >= 0) }
    stderr: StdioCollector {
      onStreamFinished: if (this.text.trim() !== "") IslandState.log("brightnessctl read failed: " + this.text.trim())
    }
  }

  // machine readable output: device,class,current,percent,max
  function applyBrightness(text, showIt) {
    const parts = text.trim().split("\n").pop().split(",");
    if (parts.length < 5) return;
    const max = Number(parts[4]);
    if (!(max > 0)) return;
    const value = Number(parts[2]) / max;
    if (backlight !== parts[0]) { backlight = parts[0]; maxBrightness = max; }
    const changed = Math.abs(value - brightnessValue) > 0.0005;
    IslandState.log("brightness " + parts[0] + " " + parts[2] + "/" + parts[4]);
    brightnessValue = value;
    if (showIt) show("brightness", value);
  }

  // Watch the backlight itself for changes made by anything else
  FileView {
    path: root.backlight !== "" ? "/sys/class/backlight/" + root.backlight + "/actual_brightness" : ""
    watchChanges: true
    onFileChanged: readProc.exec(["brightnessctl", "-m"])
  }
}

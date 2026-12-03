pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// CPU, RAM, temperature and battery for the overview. Reads /proc and /sys directly, every 2s, and only while the overview
// is open. Which temperature sensor and battery to read is worked out once at startup.
Singleton {
  id: root

  readonly property bool active: IslandState.view === "overview"
  readonly property string sysRoot: Quickshell.env("QS_SYS_ROOT") ?? "" // tests point this at a fake /sys

  property real cpu: 0          // 0..1
  property real ram: 0          // 0..1
  property real ramUsedGiB: 0
  property real temp: -1        // °C, -1 when no sensor
  property real battery: -1     // 0..1, -1 when there is no battery
  property bool charging: false

  property string tempPath: ""
  property string batteryPath: ""

  // Find the sensor and battery once: CPU package sensor (coretemp / k10temp / zenpower) if there is one, else the
  // x86_pkg_temp thermal zone, else the first zone; and the first BAT* power supply.
  Process {
    running: true
    command: ["sh", "-c", `r="${root.sysRoot}"
      for h in "$r"/sys/class/hwmon/hwmon*; do
        case "$(cat "$h/name" 2>/dev/null)" in coretemp|k10temp|zenpower|cpu_thermal) [ -f "$h/temp1_input" ] && { echo "temp $h/temp1_input"; break; } ;; esac
      done
      for z in "$r"/sys/class/thermal/thermal_zone*; do [ "$(cat "$z/type" 2>/dev/null)" = x86_pkg_temp ] && { echo "zone $z/temp"; break; }; done
      for z in "$r"/sys/class/thermal/thermal_zone*; do [ -f "$z/temp" ] && { echo "anyzone $z/temp"; break; }; done
      for b in "$r"/sys/class/power_supply/BAT*; do [ -f "$b/capacity" ] && { echo "bat $b"; break; }; done`]
    stdout: StdioCollector {
      onStreamFinished: {
        const found = {};
        for (const line of this.text.trim().split("\n")) {
          const i = line.indexOf(" ");
          if (i > 0) found[line.slice(0, i)] = line.slice(i + 1);
        }
        root.tempPath = found.temp ?? found.zone ?? found.anyzone ?? "";
        root.batteryPath = found.bat ?? "";
        IslandState.log("stats: temp sensor '" + root.tempPath + "', battery '" + root.batteryPath + "'");
      }
    }
  }

  Timer {
    interval: 2000
    repeat: true
    triggeredOnStart: true
    running: root.active
    onTriggered: {
      stat.reload();
      meminfo.reload();
      if (root.tempPath !== "") tempFile.reload();
      if (root.batteryPath !== "") { capFile.reload(); statusFile.reload(); }
    }
  }

  // CPU: busy share of the time since the last read
  property var lastCpu: null
  FileView {
    id: stat
    path: root.sysRoot + "/proc/stat"
    blockLoading: true
    onLoaded: {
      const f = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number); // guest time is already inside user
      const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0);
      if (root.lastCpu && total > root.lastCpu.total)
        root.cpu = 1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total);
      root.lastCpu = { idle: idle, total: total };
    }
  }

  FileView {
    id: meminfo
    path: root.sysRoot + "/proc/meminfo"
    blockLoading: true
    onLoaded: {
      const kb = key => Number((text().match(new RegExp("^" + key + ":\\s+(\\d+)", "m")) ?? [0, 0])[1]);
      const total = kb("MemTotal"), avail = kb("MemAvailable");
      if (total > 0) { root.ram = 1 - avail / total; root.ramUsedGiB = (total - avail) / 1048576; }
    }
  }

  FileView {
    id: tempFile
    path: root.tempPath
    blockLoading: true
    onLoaded: root.temp = Number(text().trim()) / 1000
  }

  FileView {
    id: capFile
    path: root.batteryPath !== "" ? root.batteryPath + "/capacity" : ""
    blockLoading: true
    onLoaded: root.battery = Number(text().trim()) / 100
  }

  FileView {
    id: statusFile
    path: root.batteryPath !== "" ? root.batteryPath + "/status" : ""
    blockLoading: true
    onLoaded: root.charging = text().trim() === "Charging" || text().trim() === "Full"
  }
}

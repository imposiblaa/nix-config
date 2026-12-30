pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Bluetooth state for the island, on top of Quickshell's BlueZ backend.
// Everything the island needs is flattened out here so the views stay dumb (and so a mock can stand in for testing).
Singleton {
  id: root

  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property bool available: adapter !== null

  property bool enabled: adapter?.enabled ?? false
  onEnabledChanged: if (adapter && adapter.enabled !== enabled) adapter.enabled = enabled

  readonly property var connectedDevices: adapter?.devices.values.filter(d => d.connected) ?? []
  readonly property bool connected: connectedDevices.length > 0
  readonly property string summary: connected
    ? connectedDevices[0].name + (connectedDevices.length > 1 ? " +" + (connectedDevices.length - 1) : "")
    : enabled ? "Not connected" : "Off"

  // Connected first, then paired, then whatever else is nearby. Unnamed devices (BlueZ falls back to the MAC) are noise.
  readonly property var devices: {
    if (!adapter || !enabled) return [];
    const rank = d => d.connected ? 0 : d.paired ? 1 : 2;
    return adapter.devices.values
      .filter(d => d.name !== "" && !/^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(d.name))
      .map(d => ({ device: d, name: d.name, icon: d.icon, connected: d.connected, paired: d.paired,
                   busy: d.state === BluetoothDeviceState.Connecting || d.pairing,
                   battery: d.batteryAvailable ? d.battery : -1 }))
      .sort((a, b) => (rank(a.device) - rank(b.device)) || a.name.localeCompare(b.name));
  }

  // Scan only while the island is showing the list
  function setScanning(on) {
    if (adapter && adapter.enabled) adapter.discovering = on;
  }

  property string pairing: "" // address of a device we're pairing so we can connect once that's done

  function toggle(entry) {
    const d = entry.device;
    if (d.connected) d.disconnect();
    else if (d.paired) d.connect();
    else {
      pairing = d.address;
      d.trusted = true;
      d.pair();
    }
  }

  Instantiator {
    model: root.adapter?.devices ?? null
    delegate: Connections {
      required property BluetoothDevice modelData
      target: modelData
      function onPairedChanged() {
        if (modelData.paired && root.pairing === modelData.address) {
          root.pairing = "";
          modelData.connect();
        }
      }
    }
  }
}

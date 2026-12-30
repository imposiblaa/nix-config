pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// Wi-Fi state for the island, on top of Quickshell's NetworkManager backend.
// Everything the island needs is flattened out here so the views stay dumb (and so a mock can stand in for testing).
Singleton {
  id: root

  readonly property WifiDevice device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
  readonly property bool available: device !== null

  property bool enabled: Networking.wifiEnabled
  onEnabledChanged: if (Networking.wifiEnabled !== enabled) Networking.wifiEnabled = enabled

  // The network we're on, if any
  readonly property var active: device?.networks.values.find(n => n.connected) ?? null
  readonly property bool connected: active !== null
  readonly property bool connecting: device?.state === ConnectionState.Connecting
  readonly property string ssid: active?.name ?? ""
  readonly property real strength: active?.signalStrength ?? 0

  // Networks in range, current one first, then strongest
  readonly property var networks: {
    if (!device || !enabled) return [];
    const open = [WifiSecurityType.Open, WifiSecurityType.Owe];
    return device.networks.values
      .filter(n => n.name !== "" && (n.connected || n.signalStrength > 0))
      .map(n => ({ network: n, name: n.name, strength: n.signalStrength, active: n.connected,
                   known: n.known, secure: !open.includes(n.security),
                   busy: n.state === ConnectionState.Connecting }))
      .sort((a, b) => (b.active - a.active) || (b.strength - a.strength));
  }

  // Scan only while the island is showing the list
  function setScanning(on) {
    if (device) device.scannerEnabled = on && enabled;
  }

  // Needs a password when it's secured and NetworkManager has no saved profile for it
  function needsPassword(entry) {
    return entry.secure && !entry.known;
  }

  function connect(entry, psk) {
    if (entry.active) entry.network.disconnect();
    else if (psk) entry.network.connectWithPsk(psk);
    else entry.network.connect();
  }
}

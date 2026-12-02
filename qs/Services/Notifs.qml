pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon. Popups queue up and the island shows them one at a time.
Singleton {
  id: root

  property var queue: []
  // Critical notifications that have been tucked into the clock's dot
  property var collapsed: []

  readonly property Notification current: queue.find(n => !collapsed.includes(n)) ?? null
  readonly property int pending: Math.max(0, queue.filter(n => !collapsed.includes(n)).length - 1)
  readonly property bool criticalPending: queue.some(n => n.urgency === NotificationUrgency.Critical)
  readonly property bool criticalCollapsed: collapsed.length > 0

  // How long the current popup stays up (ms). Critical ones stay a bit longer, then collapse into the clock's dot instead of expiring.
  readonly property int timeout: {
    if (!current) return 0;
    if (current.urgency === NotificationUrgency.Critical) return 7000;
    // expireTimeout is in milliseconds (quickshell 0.3 passes the D-Bus value through)
    const base = current.expireTimeout > 0 ? Math.min(current.expireTimeout, 10000) : 5000;
    // don't let a burst hold the island for long
    return pending > 0 ? Math.min(base, 2500) : base;
  }

  function collapse(n) {
    if (!collapsed.includes(n)) collapsed = [...collapsed, n];
  }

  function expandCritical() {
    collapsed = [];
  }

  function clear() {
    for (const n of queue) n.dismiss();
    queue = [];
    collapsed = [];
  }

  function remove(n) {
    queue = queue.filter(q => q !== n);
    collapsed = collapsed.filter(q => q !== n);
  }

  NotificationServer {
    id: server
    keepOnReload: false
    bodySupported: true
    bodyMarkupSupported: false
    actionsSupported: true
    imageSupported: true

    onNotification: n => {
      n.tracked = true;
      n.closed.connect(() => root.remove(n));
      root.queue = [...root.queue, n];
    }
  }
}

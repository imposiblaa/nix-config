pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon. Popups queue up and the island shows them one at a time.
Singleton {
  id: root

  property var queue: []
  readonly property Notification current: queue.length > 0 ? queue[0] : null
  readonly property int pending: Math.max(0, queue.length - 1)

  // How long the current popup stays up (ms). Critical notifications stay until dismissed.
  readonly property int timeout: {
    if (!current) return 0;
    if (current.urgency === NotificationUrgency.Critical) return 0;
    // expireTimeout is in milliseconds (quickshell 0.3 passes the D-Bus value through)
    const base = current.expireTimeout > 0 ? Math.min(current.expireTimeout, 10000) : 5000;
    // don't let a burst hold the island for long
    return pending > 0 ? Math.min(base, 2500) : base;
  }

  function clear() {
    for (const n of queue) n.dismiss();
    queue = [];
  }

  function remove(n) {
    queue = queue.filter(q => q !== n);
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

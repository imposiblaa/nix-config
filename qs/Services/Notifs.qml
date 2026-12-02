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
    return current.expireTimeout > 0 ? Math.min(current.expireTimeout * 1000, 10000) : 5000;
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

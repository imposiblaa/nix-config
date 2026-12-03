pragma Singleton

import QtQuick
import qs
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon. Popups queue up and the island shows them one at a time.
Singleton {
  id: root

  property var queue: []
  // Everything that came in, newest first, for the notification center. Plain records, so they outlive the popup.
  property var history: []
  readonly property int historyLimit: 100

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
    const base = current.expireTimeout > 0 ? Math.min(current.expireTimeout, Theme.notifTimeoutMax) : Theme.notifTimeout;
    // don't let a burst hold the island for long
    return pending > 0 ? Math.min(base, Theme.notifTimeoutBurst) : base;
  }

  function collapse(n) {
    if (!collapsed.includes(n)) collapsed = [...collapsed, n];
  }

  function expandCritical() {
    collapsed = [];
  }

  function removeHistory(id) {
    history = history.filter(h => h.id !== id);
  }

  function clearHistory() {
    history = [];
  }

  property int nextId: 1

  function record(n) {
    const rec = {
      id: nextId++,
      appName: n.appName !== "" ? n.appName : "Other",
      summary: n.summary,
      body: n.body,
      critical: n.urgency === NotificationUrgency.Critical,
      image: n.image !== "" ? n.image : n.appIcon,
      time: Date.now()
    };
    history = [rec, ...history].slice(0, historyLimit);
    // apps can replace a notification in place (progress, now playing): keep the record current
    const update = () => { history = history.map(h => h.id === rec.id ? Object.assign({}, h, { summary: n.summary, body: n.body }) : h); };
    n.summaryChanged.connect(update);
    n.bodyChanged.connect(update);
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
      root.record(n);
      n.closed.connect(() => root.remove(n));
      root.queue = [...root.queue, n];
    }
  }
}

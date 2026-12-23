pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Persisted because matugen hot-reloads the whole shell on every wallpaper change.
Singleton {
    id: root

    readonly property alias tracked: server.trackedNotifications

    // Newest first. Plain data: the live Notification and its actions don't survive a reload.
    property var history: []
    property int unread: 0
    property bool dnd: false

    readonly property int maxHistory: 100
    readonly property string path: Quickshell.env("HOME") + "/.local/state/quickshell-notifications/state.json"
    property int seq: 0

    // appIcon is usually a theme icon name rather than a path.
    function iconFor(e: var): string {
        if (e.image) return e.image;
        if (!e.appIcon) return "";
        if (e.appIcon.startsWith("/")) return "file://" + e.appIcon;
        if (e.appIcon.includes("://")) return e.appIcon;
        return Quickshell.iconPath(e.appIcon, true);
    }

    function dismissAll(): void {
        const notifications = Array.from(server.trackedNotifications.values);
        for (const notification of notifications) notification.dismiss();
    }

    function toggleDnd(): void {
        root.dnd = !root.dnd;
        saveTimer.restart();
    }

    function remove(uid: string): void {
        root.history = root.history.filter(e => e.uid !== uid);
        saveTimer.restart();
    }

    function clearHistory(): void {
        root.history = [];
        root.unread = 0;
        saveTimer.restart();
    }

    function markRead(): void {
        if (root.unread === 0) return;
        root.unread = 0;
        saveTimer.restart();
    }

    // image://... URLs point into this process's memory and are dead after a reload.
    function keepablePath(s: string): string {
        if (!s) return "";
        if (s.startsWith("/")) return "file://" + s;
        if (s.startsWith("file://")) return s;
        return "";
    }

    function record(n: var): void {
        root.seq++;
        const entry = {
            uid: Date.now().toString(36) + "-" + root.seq,
            appName: n.appName || "Unknown",
            appIcon: n.appIcon || "",
            image: root.keepablePath(n.image || ""),
            summary: n.summary || "",
            body: n.body || "",
            urgency: n.urgency,
            time: Date.now()
        };
        root.history = [entry].concat(root.history).slice(0, root.maxHistory);
        root.unread++;
        saveTimer.restart();
    }

    IpcHandler {
        target: "notifications"
        function dismiss(): void { root.dismissAll(); }
        function toggleDnd(): void { root.toggleDnd(); }
        function clear(): void { root.clearHistory(); }
        function status(): string { return (root.dnd ? "dnd" : "on") + "\t" + root.unread + " unread\t" + root.history.length + " stored"; }
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        inlineReplySupported: false

        onNotification: notification => {
            root.record(notification);
            // Critical ones get through DND.
            if (root.dnd && notification.urgency !== NotificationUrgency.Critical) return;
            notification.tracked = true;
        }
    }

    // ---- persistence ------------------------------------------------------
    Timer {
        id: saveTimer
        interval: 500
        onTriggered: file.setText(JSON.stringify({ dnd: root.dnd, unread: root.unread, history: root.history }))
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        blockLoading: true
    }

    Component.onCompleted: {
        try {
            const t = file.text();
            if (!t) return;
            const d = JSON.parse(t);
            root.dnd = d.dnd === true;
            root.unread = d.unread || 0;
            root.history = Array.isArray(d.history) ? d.history.slice(0, root.maxHistory) : [];
        } catch (e) {
            // Mangled file: start empty, the next save rewrites it.
        }
    }
}

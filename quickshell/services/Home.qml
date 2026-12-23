pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// `problems` is sorted worst first; the bar shows only the first.
Singleton {
    id: root

    property var server: null
    property var tailnet: null
    property var backup: null
    property bool loaded: false
    property int misses: 0
    // Panel or dashboard open: poll faster.
    property int watchers: 0

    readonly property bool configured: Local.homeserver !== ""
    readonly property bool shown: configured || Sync.state !== "off"
    readonly property var peers: tailnet ? tailnet.peers : []
    readonly property int online: peers.filter(p => p.online).length + (tailnet && tailnet.up ? 1 : 0)
    // One dropped poll isn't an outage.
    readonly property bool serverDown: configured && misses >= 2
    readonly property real backupAge: backup ? Time.now.getTime() / 1000 - backup.last : 0

    // [{short, text}]: `short` fits the bar.
    readonly property var problems: {
        const out = [];
        const tailOff = tailnet !== null && !tailnet.up;
        if (tailOff) out.push({ short: "tailnet off", text: "Tailscale is stopped" });
        else if (serverDown) out.push({ short: "server down", text: "Homeserver unreachable" });
        if (Sync.state === "offline" && !tailOff && !serverDown)
            out.push({ short: "sync offline", text: "Syncthing can't reach the homeserver" });
        if (Sync.state.startsWith("unsent"))
            out.push({ short: Sync.state, text: Sync.state.split(" ")[1] + " local changes can't be sent: folder is receive-only" });
        for (const i of server ? server.issues : [])
            out.push({ short: "server", text: "Server: " + i });
        // Two days, so a machine that was off overnight isn't a problem at login.
        if (backup && !backup.running && backup.last === 0)
            out.push({ short: "no backup", text: "This PC has never been backed up" });
        else if (backup && !backup.running && backupAge > 2 * 86400)
            out.push({ short: "backup " + ago(backup.last), text: "No backup from this PC for " + Math.floor(backupAge / 86400) + " days" });
        return out;
    }

    function span(s: real): string {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return d > 0 ? d + "d" : h > 0 ? h + "h" : Math.max(0, m) + "m";
    }
    function ago(epoch: real): string { return span(Time.now.getTime() / 1000 - epoch); }

    function refresh(): void { if (!proc.running) proc.running = true; }
    function backUp(): void {
        Quickshell.execDetached(["systemctl", "--user", "start", "--no-block", "backup.service"]);
        soon.restart();
    }
    function openSsh(): void { Quickshell.execDetached(["kitty", "-e", "ssh", Local.homeserver]); }

    onWatchersChanged: if (watchers > 0) refresh()

    Process {
        id: proc
        command: [Qt.resolvedUrl("../scripts/home.sh").toString().replace("file://", ""), Local.homeserver]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { console.warn("home.sh: bad output", text); return; }
                root.misses = d.server ? 0 : root.misses + 1;
                if (d.server || root.misses >= 2) root.server = d.server;
                root.tailnet = d.tailnet;
                root.backup = d.backup;
                root.loaded = true;
            }
        }
    }

    Timer { id: soon; interval: 1500; onTriggered: root.refresh() }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: root.watchers > 0 ? 10000 : 60000
        onTriggered: root.refresh()
    }
}

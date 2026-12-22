pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Whether the homeserver has everything this machine has, from
// `sync-setup.sh --status`: synced | syncing N | paused | offline | off (no Syncthing).
// Shown through the bar's house icon (services/Home.qml).
Singleton {
    id: root

    property string state: "off"
    // Per folder, from --info: { id, state, downItems, downBytes, upItems, upBytes }.
    property var folders: []
    // Panel open: poll faster, and also fetch the folder breakdown.
    property bool detailed: false
    onDetailedChanged: if (detailed && !info.running) info.running = true

    readonly property bool paused: state === "paused"
    readonly property color color: state === "offline" ? Theme.red : paused ? Theme.dim
        : state === "synced" ? Theme.green : Theme.yellow
    readonly property real upBytes: folders.reduce((a, f) => a + f.upBytes, 0)
    readonly property real downBytes: folders.reduce((a, f) => a + f.downBytes, 0)

    function toggle(): void {
        act.command = [script, paused ? "--resume" : "--pause"];
        act.running = true;
    }

    // Interactive, so its permission prompts still ask before it touches anything.
    // The hub's address comes from Claude's memory: keep addresses out of this public repo.
    function askClaude(): void {
        Quickshell.execDetached(["kitty", "--directory", Quickshell.env("HOME") + "/dotfiles", "-e",
            "claude", "--model", "haiku",
            "Syncthing here is stuck: `./sync-setup.sh --status` says \"" + state + "\". " +
            "Find the root cause with `./sync-setup.sh --info` and the Syncthing REST API, here and on the " +
            "homeserver hub (check which machine you are on first). Fix it, asking me before deleting anything, " +
            "then confirm --status says synced."]);
    }

    function fmtBytes(b: real): string {
        if (b < 1024) return Math.round(b) + " B";
        const u = ["KB", "MB", "GB", "TB"];
        let i = -1;
        do { b /= 1024; i++; } while (b >= 1024 && i < u.length - 1);
        return b.toFixed(b < 10 ? 1 : 0) + " " + u[i];
    }

    readonly property string script: Quickshell.env("HOME") + "/dotfiles/sync-setup.sh"

    Process {
        id: act
        onRunningChanged: if (!running) { proc.running = true; info.running = true; }
    }

    Process {
        id: info
        command: [root.script, "--info"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.folders = JSON.parse(text); } catch (e) { root.folders = []; }
            }
        }
    }

    Process {
        id: proc
        command: [root.script, "--status"]
        stdout: StdioCollector {
            onStreamFinished: root.state = text.trim() || "off"
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: root.detailed ? 3000 : 10000
        onTriggered: {
            if (!proc.running) proc.running = true;
            if (root.detailed && !info.running) info.running = true;
        }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Kept in ~/.local/state: ~/.config is linked into the repo and would sync to every machine.
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.local/state/quickshell-launcher/usage.json"

    // { "<desktop id>": { count, last (epoch ms) } }
    property var entries: ({})

    function countFor(id: string): int {
        const e = root.entries[id];
        return e ? (e.count ?? 0) : 0;
    }

    function lastFor(id: string): real {
        const e = root.entries[id];
        return e ? (e.last ?? 0) : 0;
    }

    function record(id: string): void {
        if (!id)
            return;
        // Reassigned, not mutated: QML only re-evaluates bindings on `entries` then.
        const next = Object.assign({}, root.entries);
        next[id] = {
            count: root.countFor(id) + 1,
            last: Date.now()
        };
        root.entries = next;

        file.setText(JSON.stringify(next));
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        blockLoading: true
    }

    Component.onCompleted: {
        try {
            const text = file.text();
            if (text) root.entries = JSON.parse(text);
        } catch (e) {
            // Mangled file: start empty, the next launch rewrites it.
        }
    }
}

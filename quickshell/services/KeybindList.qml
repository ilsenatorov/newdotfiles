pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// With the Lua config, Hyprland only reports binds that carry a description.
Singleton {
    id: root

    // [{ label, sublabel, glyph, key }] -- already in ui/Picker.qml's shape.
    property var items: []

    readonly property var mods: [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]]

    function keyName(k: string): string {
        const names = {
            "mouse:272": "Left drag", "mouse:273": "Right drag",
            "mouse_down": "Scroll ↓", "mouse_up": "Scroll ↑",
            "Return": "Enter", "slash": "/", "Print": "PrtSc",
            "left": "←", "right": "→", "up": "↑", "down": "↓"
        };
        return names[k] ?? (k.length === 1 ? k.toUpperCase() : k.replace(/^XF86/, ""));
    }

    // Binds sit on physical keys; label them with graphite's letter for that key.
    readonly property var codeLabels: ({
        24: "B", 25: "L", 26: "D", 27: "W", 28: "Z", 29: ";", 30: "F", 31: "O", 32: "U", 33: "J",
        38: "N", 39: "R", 40: "T", 41: "S", 42: "G", 43: "Y", 44: "H", 45: "A", 46: "E", 47: "I",
        52: "X", 53: "M", 54: "C", 55: "V", 56: "Q"
    })

    function combo(b: var): string {
        const parts = root.mods.filter(m => (b.modmask & m[0]) !== 0).map(m => m[1]);
        parts.push(b.key ? root.keyName(b.key) : (root.codeLabels[b.keycode] ?? "code:" + b.keycode));
        return parts.join(" + ");
    }

    // Run on every open, so a reloaded config shows without restarting the shell.
    function refresh(): void {
        proc.running = false;
        proc.running = true;
    }

    Process {
        id: proc
        command: ["hyprctl", "binds", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.items = JSON.parse(text).map(b => ({
                        label: b.description || (b.key + " (" + b.dispatcher + ")"),
                        sublabel: root.combo(b) + (b.submap ? "  [" + b.submap + "]" : ""),
                        glyph: b.mouse ? "󰍽" : "󰌌",
                        key: { type: "keybind" }
                    }));
                } catch (e) {
                    root.items = [];
                }
            }
        }
    }
}

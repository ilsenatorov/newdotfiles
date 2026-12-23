pragma Singleton

import QtQuick
import Quickshell

// execDetached: a Process would die with the menu that started it.
Singleton {
    id: root

    // `destructive` ends the session, so the search asks twice.
    readonly property var items: [
        { key: "lock", label: "Lock", glyph: "󰌾", destructive: false },
        { key: "sleep", label: "Sleep", glyph: "󰒲", destructive: false },
        { key: "logout", label: "Logout", glyph: "󰍃", destructive: true },
        { key: "restart", label: "Restart", glyph: "󰜉", destructive: true },
        { key: "shutdown", label: "Shutdown", glyph: "󰐥", destructive: true }
    ]

    // Wait for the homeserver to have the last edits; not synced after 2 min: ask, and only a click goes ahead.
    function synced(verb: string, cmd: string): var {
        return ["sh", "-c",
            's="$HOME/dotfiles/sync-setup.sh"\n' +
            '"$s" --status >/dev/null || notify-send -t 4000 "Finishing sync" "Waiting for the homeserver to have everything"\n' +
            'st=$("$s" --wait 120 2>&1) || [ "$(notify-send -u critical -w -A default="' + verb + ' anyway" "Not synced" ' +
            '"$st. Click to ' + verb + ' anyway, dismiss to cancel.")" = default ] || exit 0\n' +
            cmd];
    }

    readonly property var actions: ({
            "lock": ["sh", "-c", "pidof hyprlock || hyprlock"],
            // Muting first stops audio blaring on resume.
            "sleep": synced("sleep", "pactl set-sink-mute @DEFAULT_SINK@ 1; systemctl suspend"),
            // A Lua expression: the Lua config has no classic `exit` dispatcher.
            "logout": ["hyprctl", "dispatch", "hl.dsp.exit()"],
            "restart": synced("restart", "systemctl reboot"),
            "shutdown": synced("shut down", "systemctl poweroff")
        })

    function run(key: string): void {
        const cmd = root.actions[key];
        if (cmd) Quickshell.execDetached(cmd);
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Not persisted on purpose: a forgotten toggle surviving a reboot keeps a laptop awake for good.
Singleton {
    id: root

    property bool enabled: false

    function toggle(): void { root.enabled = !root.enabled; }

    IpcHandler {
        target: "caffeine"

        function toggle(): void { root.toggle(); }
        function get(): string { return root.enabled ? "on" : "off"; }
    }
}

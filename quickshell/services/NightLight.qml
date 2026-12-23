pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// `hyprctl hyprsunset` is a plain request, not a dispatch string, so the Lua config doesn't break it.
Singleton {
    id: root

    readonly property int minK: 2500
    readonly property int maxK: 6500

    property bool available: false
    property bool enabled: true
    property int temperature: 3000

    readonly property string path: Quickshell.env("HOME") + "/.local/state/quickshell-nightlight/state.json"
    property bool loaded: false

    function setEnabled(on: bool): void {
        root.enabled = on;
        applyTimer.restart();
    }
    function toggle(): void { root.setEnabled(!root.enabled); }

    function setTemperature(k: int): void {
        root.temperature = Math.max(root.minK, Math.min(root.maxK, Math.round(k / 50) * 50));
        root.enabled = true;
        applyTimer.restart();
    }
    function nudge(dk: int): void { root.setTemperature(root.temperature + dk); }

    // One request per pause, not one per pixel dragged.
    Timer {
        id: applyTimer
        interval: 120
        onTriggered: {
            Quickshell.execDetached(root.enabled
                ? ["hyprctl", "hyprsunset", "temperature", String(root.temperature)]
                : ["hyprctl", "hyprsunset", "identity"]);
            file.setText(JSON.stringify({ enabled: root.enabled, temperature: root.temperature }));
        }
    }

    // hyprsunset starts alongside the shell, so an early probe can beat it: retry for ~10 s.
    property int probeTries: 0
    Process {
        id: probe
        running: true
        command: ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            onStreamFinished: {
                const k = parseInt(text.trim());
                root.available = !isNaN(k) && k > 0;
                if (!root.available && ++root.probeTries < 10) probeRetry.start();
                else root.restore();
            }
        }
    }

    Timer {
        id: probeRetry
        interval: 1000
        onTriggered: probe.running = true
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        blockLoading: true
    }

    function restore(): void {
        if (root.loaded) return;
        root.loaded = true;
        try {
            const t = file.text();
            if (!t) return;
            const d = JSON.parse(t);
            root.enabled = d.enabled !== false;
            if (d.temperature > 0) root.temperature = d.temperature;
            if (root.available) applyTimer.restart();
        } catch (e) {}
    }

    // qs ipc call nightlight toggle | set <kelvin> | get
    IpcHandler {
        target: "nightlight"

        function toggle(): void { root.toggle(); }
        function set(kelvin: int): void { root.setTemperature(kelvin); }
        function get(): string { return root.enabled ? String(root.temperature) : "off"; }
    }
}

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// sysfs sends no event on a backlight change, so the shell makes the change; -c backlight avoids picking an LED.
Singleton {
    id: root

    property bool available: false
    property real percent: 0

    // Only for up()/down(), so the OSD doesn't pop for the startup probe.
    signal changed

    function up(): void { root.run("5%+"); }
    function down(): void { root.run("5%-"); }

    // A held key repeats faster than brightnessctl returns; the latest step is queued, not dropped.
    property string pendingStep: ""

    function run(step: string): void {
        if (!root.available) return;
        if (setProc.running) {
            root.pendingStep = step;
            return;
        }
        setProc.command = ["brightnessctl", "-c", "backlight", "-m", "set", step];
        setProc.running = true;
    }

    // "intel_backlight,backlight,384,30%,1280" -> 0.3
    function parse(text: string, notify: bool): void {
        const f = text.trim().split("\n")[0]?.split(",") ?? [];
        if (f.length < 5) return;
        const cur = Number(f[2]), max = Number(f[4]);
        if (!(max > 0)) return;
        root.available = true;
        root.percent = cur / max;
        if (notify) root.changed();
    }

    Process {
        id: probe
        running: true
        command: ["brightnessctl", "-c", "backlight", "-m", "info"]
        stdout: StdioCollector { onStreamFinished: root.parse(text, false) }
    }

    Process {
        id: setProc
        stdout: StdioCollector { onStreamFinished: root.parse(text, true) }
        onExited: {
            const step = root.pendingStep;
            root.pendingStep = "";
            if (step !== "") root.run(step);
        }
    }

    IpcHandler {
        target: "brightness"

        function up(): void { root.up(); }
        function down(): void { root.down(); }
        function get(): string { return root.available ? String(Math.round(root.percent * 100)) : "none"; }
    }
}

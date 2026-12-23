pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Stop with SIGINT: wf-recorder then writes the mp4 index; after SIGTERM the file is often unplayable.
Singleton {
    id: root

    readonly property bool recording: proc.running && root.started
    property bool withAudio: false

    property bool started: false
    property real startedAt: 0
    property int elapsed: 0
    property string file: ""
    property string lastFile: ""

    readonly property string dir: Quickshell.env("HOME") + "/Videos/Recordings"

    function stamp(): string {
        const d = new Date();
        const p = n => String(n).padStart(2, "0");
        return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate()) + "-" + p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds());
    }

    // mode: "region" (slurp a rectangle) | "screen" (the focused monitor)
    function start(mode: string): void {
        if (proc.running) return;
        root.file = root.dir + "/recording-" + root.stamp() + ".mp4";
        const audio = root.withAudio && Audio.sink ? "--audio=" + Audio.sink.name + ".monitor" : "";
        const output = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        // 130 = slurp cancelled; `exec` so stop()'s SIGINT reaches wf-recorder, not the shell.
        const script = 'command -v wf-recorder >/dev/null || exit 127; mkdir -p "$(dirname "$1")"; '
            + 'if [ "$2" = region ]; then g=$(slurp) || exit 130; set -- "$1" "$2" "$3" "$4" -g "$g"; '
            + 'elif [ -n "$4" ]; then set -- "$1" "$2" "$3" "$4" -o "$4"; fi; '
            + 'f=$1; a=$3; shift 4; exec wf-recorder ${a:+"$a"} "$@" -f "$f"';
        proc.command = ["sh", "-c", script, "rec", root.file, mode, audio, output];
        root.started = false;
        proc.running = true;
    }

    // The timer lives here so it survives the menu that called it closing.
    function startDelayed(mode: string, ms: int): void {
        delay.mode = mode;
        delay.interval = Math.max(1, ms);
        delay.restart();
    }

    Timer {
        id: delay
        property string mode: "region"
        onTriggered: root.start(mode)
    }

    function stop(): void {
        if (proc.running) proc.signal(2);
    }

    function toggle(mode: string): void {
        if (proc.running) root.stop();
        else root.start(mode);
    }

    Process {
        id: proc

        // stderr output means it is really capturing, not still in slurp.
        stderr: SplitParser {
            onRead: line => {
                if (!root.started) {
                    root.started = true;
                    root.startedAt = Date.now();
                    root.elapsed = 0;
                }
            }
        }

        onExited: exitCode => {
            const wasStarted = root.started;
            root.started = false;
            if (exitCode === 127) {
                Quickshell.execDetached(["notify-send", "Recorder: wf-recorder not installed", "pacman -S wf-recorder"]);
            } else if (exitCode === 130 && !wasStarted) {
                // region pick cancelled
            } else if (wasStarted) {
                root.lastFile = root.file;
                Quickshell.execDetached(["notify-send", "-i", "video-x-generic", "Recording saved", root.file]);
            } else {
                Quickshell.execDetached(["notify-send", "-u", "critical", "Recording failed", "wf-recorder exited with " + exitCode]);
            }
        }
    }

    Timer {
        running: root.recording
        repeat: true
        interval: 1000
        onTriggered: root.elapsed = Math.floor((Date.now() - root.startedAt) / 1000)
    }

    function elapsedText(): string {
        const s = root.elapsed;
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // qs ipc call recorder toggle region|screen | stop | status
    IpcHandler {
        target: "recorder"

        function toggle(mode: string): void { root.toggle(mode === "screen" ? "screen" : "region"); }
        function stop(): void { root.stop(); }
        function status(): string { return root.recording ? "recording\t" + root.elapsedText() + "\t" + root.file : "idle"; }
    }
}

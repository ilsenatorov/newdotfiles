pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lives outside ~/.config's linked dirs, which are in the repo and would sync to every machine.
Singleton {
    id: root

    readonly property real uiScale: num("UI_SCALE", 1.0)

    // An absent key keeps its default; a present but empty one hides that pill.
    readonly property var barLeft: list("BAR_LEFT", ["workspaces", "clock", "battery"])
    readonly property var barCenter: list("BAR_CENTER", ["media"])
    readonly property var barRight: list("BAR_RIGHT", ["network", "bluetooth", "audio", "notifications", "status", "language"])

    // ssh destination, e.g. user@host; empty hides the homeserver everywhere.
    readonly property string homeserver: root.values["HOMESERVER"] || ""

    // Weather stays off until both are set; coordinates don't belong in this public repo.
    readonly property real weatherLat: num("WEATHER_LAT", NaN)
    readonly property real weatherLon: num("WEATHER_LON", NaN)
    readonly property bool svcWeather: bool_("SVC_WEATHER", true) && !isNaN(weatherLat) && !isNaN(weatherLon)
    readonly property bool svcClaudeUsage: bool_("SVC_CLAUDE_USAGE", true)
    readonly property bool svcGpu: bool_("SVC_GPU", true)
    readonly property int sysmonIntervalFast: num("SYSMON_INTERVAL_FAST", 2000)
    readonly property int sysmonIntervalSlow: num("SYSMON_INTERVAL_SLOW", 10000)

    property var values: ({})

    function num(key: string, def: real): real {
        const v = root.values[key];
        if (v === undefined || v === "") return def;
        const n = Number(v);
        return isNaN(n) ? def : n;
    }

    function bool_(key: string, def: bool): bool {
        const v = root.values[key];
        if (v === undefined || v === "") return def;
        return v !== "0" && v.toLowerCase() !== "false";
    }

    function list(key: string, def: var): var {
        const v = root.values[key];
        if (v === undefined) return def;
        if (v === "") return [];
        return v.split(",").map(s => s.trim()).filter(s => s.length > 0);
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/dotfiles/local.conf"
        blockLoading: true
        watchChanges: true
        printErrors: false

        onLoaded: root.parse()
        onFileChanged: reload()
        onTextChanged: root.parse()
    }

    function parse(): void {
        const out = {};
        const text = file.text();
        if (text) {
            for (const line of text.split("\n")) {
                const t = line.trim();
                if (t === "" || t.startsWith("#")) continue;
                const eq = t.indexOf("=");
                if (eq < 0) continue;
                // "KEY=val   # note": the template's own lines carry trailing comments.
                out[t.slice(0, eq).trim()] = t.slice(eq + 1).replace(/\s+#.*$/, "").trim();
            }
        }
        root.values = out;
    }

    Component.onCompleted: parse()
}

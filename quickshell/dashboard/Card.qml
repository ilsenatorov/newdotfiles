import QtQuick
import Quickshell
import ".."
import "../ui"
import "../bar/modules"
import "../services"

Item {
    id: root

    implicitWidth: Theme.cardW
    implicitHeight: Theme.cardH

    property bool ready: false
    Component.onCompleted: {
        root.ready = true;
        // Processes/NVMe sampling only while this is open.
        SysMon.procsActive = true;
        Home.watchers++;
        Sync.detailed = true;
        root.forceActiveFocus();
    }
    Component.onDestruction: {
        SysMon.procsActive = false;
        Home.watchers--;
        Sync.detailed = false;
    }

    focus: true
    Keys.onPressed: event => {
        if (event.text.toLowerCase() !== "m") return;
        SysMon.procsByMem = !SysMon.procsByMem;
        event.accepted = true;
    }

    readonly property real sc: Theme.s
    readonly property int gap: Math.round(12 * sc)

    readonly property color cCpu: Colors.green
    readonly property color cRam: Colors.cyan
    readonly property color cGpu: Colors.orange
    readonly property color cDown: Colors.blue
    readonly property color cUp: Colors.purple
    readonly property color cDisk: Colors.accentAlt

    readonly property bool gpu: SysMon.gpuAvailable

    // "2h 14m" / "3d 6h" until `ms`, against the minute clock.
    function until(ms: real): string {
        const s = Math.max(0, (ms - Time.now.getTime()) / 1000);
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return d > 0 ? d + "d " + h + "h" : (h > 0 ? h + "h " + m + "m" : m + "m");
    }

    function chip(c: color, text: string): string {
        return "<font color='" + c + "'>●</font> " + text;
    }

    // Big-number gauge tile: ring on the left, value/word pairs beside it.
    component GaugeTile: Tile {
        id: gt

        property real value: 0
        property color hue: Colors.accent
        property string label
        property var lines: []          // [{v, k, c?}]

        shown: root.ready

        Ring {
            id: ring
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(parent.height, Math.round(parent.width * 0.5))
            height: width
            value: gt.value
            color: Theme.level(gt.value, 0.8, 0.92, gt.hue)
            label: gt.label
        }

        Column {
            anchors.left: ring.right
            anchors.leftMargin: Math.round(12 * root.sc)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(6 * root.sc)

            Repeater {
                model: gt.lines

                Text {
                    required property var modelData
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    font.family: Theme.font
                    font.pixelSize: Math.round(16 * root.sc)
                    color: modelData.c ?? Theme.fg
                    text: modelData.v + " <font color='" + Theme.dim + "' size='2'>" + modelData.k + "</font>"
                }
            }
        }
    }

    Surface {
        anchors.fill: parent
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.pad

        readonly property real colW: (width - 3 * root.gap) / 4
        function span(n: int): real { return n * colW + (n - 1) * root.gap; }

        // ---- header: clock, machine identity, current weather -------------
        Item {
            id: header
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.round(56 * root.sc)

            Row {
                id: clock
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(14 * root.sc)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    text: Time.hh + "<font color='" + Colors.accent + "'>:</font>" + Time.mm
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Math.round(44 * root.sc)
                    font.weight: Font.Light
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(2 * Theme.s)

                    Text {
                        text: Qt.formatDateTime(Time.now, "dddd").toUpperCase()
                        color: Colors.accent
                        font.family: Theme.font
                        font.pixelSize: Math.round(13 * root.sc)
                        font.letterSpacing: 2
                    }
                    Text {
                        text: Qt.formatDateTime(Time.now, "dd MMM yyyy").toUpperCase()
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Math.round(13 * root.sc)
                        font.letterSpacing: 2
                    }
                }
            }

            Row {
                id: weatherNow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(10 * root.sc)
                visible: Weather.valid

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.bucket.icon
                    color: Colors.orange
                    font.family: Theme.font
                    font.pixelSize: Math.round(30 * root.sc)
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: Math.round(Weather.tempC) + "°"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Math.round(26 * root.sc)
                        font.weight: Font.Light
                    }
                    Text {
                        text: Weather.bucket.label
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Math.round(13 * root.sc)
                        font.letterSpacing: 1.5
                    }
                }
            }

            Battery {
                visible: shown
                anchors.right: weatherNow.visible ? weatherNow.left : parent.right
                anchors.rightMargin: weatherNow.visible ? Math.round(24 * root.sc) : 0
                anchors.verticalCenter: parent.verticalCenter
                color: charging || full ? Colors.green : Theme.level(1 - pct / 100, 0.7, 0.85, Theme.fg)
                font.pixelSize: Theme.fsLabel
            }

            Rectangle {
                visible: Home.problems.length > 0
                anchors.centerIn: parent
                width: Math.min(problemText.implicitWidth + Math.round(28 * root.sc), Math.round(parent.width * 0.5))
                height: Math.round(38 * root.sc)
                radius: Theme.radius - Math.round(2 * root.sc)
                color: "transparent"
                border.width: 1
                border.color: Theme.red

                Text {
                    id: problemText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - Math.round(28 * root.sc))
                    elide: Text.ElideRight
                    text: Home.problems.length === 0 ? "" : "󰀪  " + Home.problems[0].text
                        + (Home.problems.length > 1 ? "  +" + (Home.problems.length - 1) + " more" : "")
                    color: Theme.red
                    font.family: Theme.font
                    font.pixelSize: Theme.fsLabel
                }
            }
        }

        Text {
            id: versions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.round(18 * root.sc)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.StyledText
            text: Object.entries(SysMon.versions).map(([k, v]) => k + " <font color='"
                + (k === "updates" && Number(v) > 0 ? Theme.yellow : Theme.fg) + "'>" + v + "</font>").join("  ·  ")
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: Math.round(13 * root.sc)
        }

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: header.bottom
            anchors.topMargin: root.gap
            anchors.bottom: versions.top
            anchors.bottomMargin: Math.round(8 * root.sc)
            spacing: root.gap

            // ---- homeserver, sync, tailnet --------------------------------
            Row {
                visible: Theme.dashHome
                spacing: root.gap
                height: Math.round(184 * root.sc)

                Tile {
                    id: serverTile
                    readonly property var srv: Home.server
                    width: content.span(2); height: parent.height
                    index: 0; shown: root.ready
                    icon: "󰋜"; title: "Homeserver"
                    caption: Home.serverDown ? "unreachable" : srv ? "up " + Home.span(srv.up) : "checking"
                    captionColor: Home.serverDown ? Theme.red : srv ? Theme.green : Theme.dim

                    Row {
                        anchors.fill: parent
                        spacing: Math.round(24 * root.sc)
                        visible: serverTile.srv !== null

                        Column {
                            id: serverMeters
                            width: Math.round((parent.width - parent.spacing) / 2)
                            spacing: Math.round(5 * root.sc)
                            readonly property var srv: serverTile.srv ?? { load: 0, cores: 1, temp: 0, memUsed: 0, memTotal: 1, disks: [] }
                            readonly property int lw: Math.round(54 * root.sc)
                            readonly property int cap: Math.round(82 * root.sc)

                            Meter {
                                width: parent.width; captionWidth: parent.cap; labelWidth: parent.lw
                                label: "Load"
                                value: parent.srv.load / parent.srv.cores
                                barColor: Theme.level(value, 0.75, 1, root.cCpu)
                                caption: parent.srv.temp + "°"
                            }
                            Meter {
                                width: parent.width; captionWidth: parent.cap; labelWidth: parent.lw
                                label: "RAM"
                                value: parent.srv.memUsed / parent.srv.memTotal
                                barColor: Theme.level(value, 0.8, 0.92, root.cRam)
                                caption: SysMon.fmtBytes(parent.srv.memUsed)
                            }
                            Repeater {
                                model: serverMeters.srv.disks.filter(d => !d.target.startsWith("/boot")).slice(0, 3)
                                Meter {
                                    required property var modelData
                                    width: serverMeters.width; captionWidth: serverMeters.cap; labelWidth: serverMeters.lw
                                    label: modelData.target === "/" ? "root" : modelData.target.replace(/^.*\//, "")
                                    value: modelData.used / Math.max(1, modelData.used + modelData.avail)
                                    barColor: Theme.level(value, 0.85, 0.95, root.cDisk)
                                    caption: SysMon.fmtBytes(modelData.avail) + " free"
                                }
                            }
                        }

                        Column {
                            id: serverFacts
                            width: serverMeters.width
                            spacing: serverMeters.spacing
                            readonly property var srv: serverTile.srv ?? { services: [], containers: [], lastBackup: 0, updates: -1 }
                            function count(a: var): string { return a.filter(x => x.state === "ok").length + " of " + a.length; }
                            function hue(a: var): color { return a.every(x => x.state === "ok") ? Theme.green : Theme.red; }

                            Kv { label: "Services"; value: parent.count(parent.srv.services); valueColor: parent.hue(parent.srv.services) }
                            Kv { label: "Containers"; value: parent.count(parent.srv.containers); valueColor: parent.hue(parent.srv.containers) }
                            Kv {
                                label: "Last backup"
                                value: parent.srv.lastBackup > 0 ? Home.ago(parent.srv.lastBackup) + " ago" : "never"
                                valueColor: Time.now.getTime() / 1000 - parent.srv.lastBackup > 26 * 3600 ? Theme.red : Theme.green
                            }
                            Kv { label: "Updates"; value: parent.srv.updates < 0 ? "--" : parent.srv.updates }
                        }
                    }
                }

                Tile {
                    width: content.span(1); height: parent.height
                    index: 0; shown: root.ready
                    icon: "󰓦"; title: "Syncthing"
                    caption: Sync.state; captionColor: Sync.color

                    Column {
                        width: parent.width
                        spacing: Math.round(5 * root.sc)
                        visible: Sync.state !== "off"

                        Kv { label: "To send"; value: Sync.folders.length ? Sync.fmtBytes(Sync.upBytes) : "--"; valueColor: Sync.upBytes > 0 ? Theme.yellow : Theme.fg }
                        Kv { label: "To get"; value: Sync.folders.length ? Sync.fmtBytes(Sync.downBytes) : "--"; valueColor: Sync.downBytes > 0 ? Theme.yellow : Theme.fg }
                        Kv { label: "Folders idle"; value: Sync.folders.length ? Sync.folders.filter(f => f.state === "idle").length + " of " + Sync.folders.length : "--" }
                        Kv {
                            visible: Home.backup !== null
                            label: "PC backup"
                            value: !Home.backup ? "" : Home.backup.running ? "running" : Home.backup.last > 0 ? Home.ago(Home.backup.last) + " ago" : "never"
                            valueColor: Home.backupAge > 2 * 86400 ? Theme.red : Theme.green
                        }
                    }
                }

                Tile {
                    width: content.span(1); height: parent.height
                    index: 0; shown: root.ready
                    icon: "󰛳"; title: "Tailnet"
                    caption: !Home.tailnet ? "" : Home.tailnet.up ? Home.online + " of " + (Home.peers.length + 1) + " online" : "stopped"
                    captionColor: Home.tailnet && !Home.tailnet.up ? Theme.red : Theme.dim

                    Column {
                        width: parent.width
                        spacing: Math.round(5 * root.sc)

                        Repeater {
                            model: Home.peers.slice(0, 5)
                            Kv {
                                required property var modelData
                                label: modelData.name
                                dotColor: modelData.online ? Theme.green : Theme.rule
                                value: modelData.online ? modelData.link : Home.ago(modelData.seen) + " ago"
                                valueColor: Theme.dim
                            }
                        }
                    }
                }
            }

            // ---- this machine ---------------------------------------------
            Row {
                id: gauges
                spacing: root.gap
                height: Math.round(150 * root.sc)

                readonly property int count: root.gpu ? 4 : 3
                readonly property real tileW: (content.width - (count - 1) * root.gap) / count

                GaugeTile {
                    width: gauges.tileW; height: gauges.height; index: 1
                    value: SysMon.cpu; hue: root.cCpu; label: "CPU"
                    lines: [
                        { v: Math.round(SysMon.tempC) + "°", k: "temp", c: Theme.level(SysMon.tempC, 75, 85, Theme.fg) },
                        { v: SysMon.load1.toFixed(2), k: "load", c: Theme.level(SysMon.load1 / SysMon.cores, 0.75, 1, Theme.fg) },
                        { v: SysMon.uptimeText, k: "up" }
                    ]
                }
                GaugeTile {
                    width: gauges.tileW; height: gauges.height; index: 1
                    value: SysMon.ram; hue: root.cRam; label: "RAM"
                    lines: [
                        { v: SysMon.fmtBytes(SysMon.ramUsedBytes), k: "used" },
                        { v: SysMon.fmtBytes(SysMon.ramCacheBytes), k: "cache" },
                        { v: SysMon.fmtBytes(SysMon.ramTotalBytes), k: "total" }
                    ]
                }
                GaugeTile {
                    visible: root.gpu
                    width: gauges.tileW; height: gauges.height; index: 1
                    value: SysMon.gpuUtil; hue: root.cGpu; label: "GPU"
                    lines: [
                        { v: Math.round(SysMon.gpuTempC) + "°", k: "temp", c: Theme.level(SysMon.gpuTempC, 75, 85, Theme.fg) },
                        { v: SysMon.gpuPowerW >= 0 ? Math.round(SysMon.gpuPowerW) + "W" : "--", k: "power" },
                        { v: SysMon.fmtBytes(SysMon.gpuVramUsedBytes), k: "vram",
                          c: Theme.level(SysMon.gpuVramUsedBytes / Math.max(1, SysMon.gpuVramTotalBytes), 0.85, 0.95, Theme.fg) }
                    ]
                }
                Tile {
                    width: gauges.tileW; height: gauges.height
                    index: 1; shown: root.ready
                    icon: ""; title: "Disks"
                    caption: SysMon.nvmeTemps.map(t => Math.round(t) + "°").join(" ")
                    captionColor: Theme.level(Math.max(0, ...SysMon.nvmeTemps), 60, 70, Theme.dim)

                    Column {
                        id: disks
                        width: parent.width
                        spacing: Math.round(3 * root.sc)

                        Repeater {
                            model: SysMon.mounts.slice(0, 3)
                            Meter {
                                required property var modelData
                                readonly property real frac: modelData.used / Math.max(1, modelData.used + modelData.avail)
                                width: disks.width
                                label: modelData.target === "/" ? "root" : modelData.target.replace(/^.*\//, "")
                                value: frac
                                barColor: Theme.level(frac, 0.85, 0.95, root.cDisk)
                                captionWidth: Math.round(76 * root.sc)
                                caption: SysMon.fmtBytes(modelData.avail) + " free"
                                captionColor: Theme.level(frac, 0.85, 0.95, Theme.fg)
                            }
                        }
                        Meter {
                            width: parent.width
                            visible: SysMon.swapTotalBytes > 0
                            label: "Swap"
                            value: SysMon.swapTotalBytes > 0 ? SysMon.swapUsedBytes / SysMon.swapTotalBytes : 0
                            barColor: Theme.level(value, 0.5, 0.8, root.cRam)
                            captionWidth: Math.round(76 * root.sc)
                            caption: SysMon.fmtBytes(SysMon.swapUsedBytes)
                        }
                    }
                }
            }

            // ---- history graphs -------------------------------------------
            Row {
                spacing: root.gap
                height: Math.round(148 * root.sc)

                Tile {
                    width: content.span(2); height: parent.height
                    index: 2; shown: root.ready
                    icon: ""; title: "Activity · 2 min"
                    captionColor: Theme.dim
                    caption: root.chip(root.cCpu, "CPU " + Math.round(SysMon.cpu * 100) + "%")
                        + "   " + root.chip(root.cRam, "RAM " + Math.round(SysMon.ram * 100) + "%")
                        + (root.gpu ? "   " + root.chip(root.cGpu, "GPU " + Math.round(SysMon.gpuUtil * 100) + "%") : "")

                    AreaGraph {
                        anchors.fill: parent
                        series: [
                            { values: SysMon.cpuHistory, color: root.cCpu, label: "CPU" },
                            { values: SysMon.ramHistory, color: root.cRam, label: "RAM" }
                        ].concat(root.gpu ? [{ values: SysMon.gpuHistory, color: root.cGpu, label: "GPU" }] : [])
                    }
                }

                Tile {
                    id: netTile
                    width: content.span(2); height: parent.height
                    index: 2; shown: root.ready
                    icon: ""; title: "Network"
                    caption: SysMon.netIface + (SysMon.prevRx < 0 ? "" : " since boot   "
                        + "<font color='" + root.cDown + "'>▼ " + SysMon.fmtBytes(SysMon.prevRx) + "</font>   "
                        + "<font color='" + root.cUp + "'>▲ " + SysMon.fmtBytes(SysMon.prevTx) + "</font>")
                    captionColor: Theme.dim

                    Row {
                        id: rates
                        anchors.left: parent.left
                        anchors.top: parent.top
                        spacing: Math.round(22 * root.sc)

                        Text {
                            textFormat: Text.StyledText
                            text: "▼ " + SysMon.fmtRate(SysMon.netDown) + "<font color='" + Theme.dim + "' size='2'>/s</font>"
                            color: root.cDown
                            font.family: Theme.font
                            font.pixelSize: Math.round(18 * root.sc)
                        }
                        Text {
                            textFormat: Text.StyledText
                            text: "▲ " + SysMon.fmtRate(SysMon.netUp) + "<font color='" + Theme.dim + "' size='2'>/s</font>"
                            color: root.cUp
                            font.family: Theme.font
                            font.pixelSize: Math.round(18 * root.sc)
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: rates.verticalCenter
                        text: "scale " + SysMon.fmtRate(netGraph.scaleMax) + "/s"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Math.round(13 * root.sc)
                    }

                    AreaGraph {
                        id: netGraph
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: rates.bottom
                        anchors.topMargin: Math.round(6 * root.sc)
                        anchors.bottom: parent.bottom
                        mirror: true
                        autoScale: true
                        minScale: 64 * 1024
                        format: v => SysMon.fmtRate(v) + "/s"
                        series: [
                            { values: SysMon.netDownHistory, color: root.cDown, label: "▼" },
                            { values: SysMon.netUpHistory, color: root.cUp, label: "▲" }
                        ]
                    }
                }
            }

            // ---- processes, forecast, Claude ------------------------------
            Row {
                id: bottomRow
                spacing: root.gap
                height: parent.height - y

                readonly property bool weatherOn: Local.svcWeather
                readonly property bool claudeOn: ClaudeUsage.valid

                Tile {
                    width: content.span(4 - (bottomRow.weatherOn ? 1 : 0) - (bottomRow.claudeOn ? 1 : 0)); height: parent.height
                    index: 3; shown: root.ready
                    icon: ""; title: "Processes"
                    // The sort key is the bright one; m or a click flips it.
                    caption: SysMon.procsByMem ? "cpu · <font color=\"" + Theme.fg + "\">mem</font>"
                                               : "<font color=\"" + Theme.fg + "\">cpu</font> · mem"
                    captionColor: Theme.dim

                    ProcList {
                        anchors.left: parent.left
                        anchors.right: parent.right
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SysMon.procsByMem = !SysMon.procsByMem
                    }
                }

                Tile {
                    visible: bottomRow.weatherOn
                    width: content.span(1); height: parent.height
                    index: 3; shown: root.ready
                    icon: Weather.bucket.icon; iconColor: Colors.orange
                    title: "24 hours"
                    captionColor: Theme.dim
                    caption: {
                        const hs = Weather.hourly;
                        if (hs.length === 0) return "";
                        const t = hs.map(h => h.temp);
                        const rain = Math.max(...hs.map(h => h.pop));
                        return "<font color='" + Colors.orange + "'>↑ " + Math.round(Math.max(...t)) + "°</font>   "
                            + "<font color='" + Colors.cyan + "'>↓ " + Math.round(Math.min(...t)) + "°</font>   "
                            + "<font color='" + Colors.blue + "'> " + rain + "%</font>";
                    }

                    Forecast {
                        anchors.fill: parent
                    }
                }

                Tile {
                    visible: bottomRow.claudeOn
                    width: content.span(1); height: parent.height
                    index: 3; shown: root.ready
                    icon: ""; iconColor: Colors.orange
                    title: "Claude"
                    caption: ClaudeUsage.stale ? "stale" : ""
                    captionColor: Theme.dim
                    opacity: ClaudeUsage.stale ? 0.6 : 1

                    Column {
                        id: limits
                        width: parent.width
                        spacing: Math.round(14 * root.sc)

                        Repeater {
                            model: [
                                { label: "5 hours", v: ClaudeUsage.fiveHour / 100, reset: ClaudeUsage.fiveHourReset },
                                { label: "7 days", v: ClaudeUsage.sevenDay / 100, reset: ClaudeUsage.sevenDayReset }
                            ]

                            Column {
                                id: limit
                                required property var modelData
                                readonly property color hue: Theme.level(modelData.v, 0.75, 0.9, Colors.accent)
                                width: limits.width
                                spacing: Math.round(4 * root.sc)

                                Kv { label: limit.modelData.label; value: Math.round(limit.modelData.v * 100) + "%"; valueColor: limit.hue }
                                Rectangle {
                                    width: parent.width
                                    height: Math.round(8 * root.sc)
                                    radius: height / 2
                                    color: Theme.track

                                    Rectangle {
                                        width: Math.max(parent.height, parent.width * Math.min(1, limit.modelData.v))
                                        height: parent.height
                                        radius: parent.radius
                                        color: limit.hue
                                    }
                                }
                                Text {
                                    visible: limit.modelData.reset > 0
                                    text: "resets in " + root.until(limit.modelData.reset)
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: Math.round(13 * root.sc)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

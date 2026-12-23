import QtQuick
import ".."
import "../services"
import "../ui"
import "../dashboard"

// Opened from the bar's house icon: problems first, then homeserver, Syncthing, tailnet.
Column {
    id: root
    width: parent ? parent.width : Theme.panelW
    spacing: Math.round(12 * Theme.s)

    Component.onCompleted: { Sync.detailed = true; Home.watchers++; }
    Component.onDestruction: { Sync.detailed = false; Home.watchers--; }

    readonly property var moving: Sync.folders.filter(f => f.upItems + f.downItems > 0)
        .sort((a, b) => (b.upBytes + b.downBytes) - (a.upBytes + a.downBytes))
    readonly property var srv: Home.server

    component Head: Item {
        id: head
        property string glyph
        property string label
        property string status
        property color statusColor: Theme.dim
        width: root.width
        height: Math.round(22 * Theme.s)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.StyledText
            text: "<font color='" + Colors.accent + "'>" + head.glyph + "</font>  " + head.label
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fsValue
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: head.status
            color: head.statusColor
            font.family: Theme.font
            font.pixelSize: Theme.fsLabel
        }
    }

    Column {
        width: parent.width
        spacing: Math.round(4 * Theme.s)
        visible: Home.problems.length > 0

        Repeater {
            model: Home.problems
            Text {
                required property var modelData
                width: root.width
                wrapMode: Text.Wrap
                text: "󰀪  " + modelData.text
                color: Theme.red
                font.family: Theme.font
                font.pixelSize: Theme.fsLabel
            }
        }
    }

    Column {
        width: parent.width
        visible: Home.configured

        Head {
            glyph: "󰋜"; label: "Homeserver"
            status: Home.serverDown ? "unreachable" : root.srv ? "up " + Home.span(root.srv.up) : "checking"
            statusColor: Home.serverDown ? Theme.red : root.srv ? Theme.green : Theme.dim
        }
        Repeater {
            model: root.srv ? root.srv.disks.filter(d => !d.target.startsWith("/boot")) : []
            Meter {
                required property var modelData
                readonly property real frac: modelData.used / Math.max(1, modelData.used + modelData.avail)
                width: root.width
                labelWidth: Math.round(56 * Theme.s)
                captionWidth: Math.round(84 * Theme.s)
                label: modelData.target === "/" ? "root" : modelData.target.replace(/^.*\//, "")
                value: frac
                barColor: Theme.level(frac, 0.85, 0.95, Colors.accentAlt)
                caption: SysMon.fmtBytes(modelData.avail) + " free"
            }
        }
        Kv {
            visible: root.srv !== null
            label: "Containers"
            value: root.srv ? root.srv.containers.filter(c => c.state === "ok").length + " of " + root.srv.containers.length : ""
        }
    }

    Column {
        width: parent.width
        visible: Sync.state !== "off"

        Head {
            glyph: "󰓦"; label: "Syncthing"
            status: Sync.state
            statusColor: Sync.color
        }
        Kv {
            visible: root.moving.length === 0
            label: "Folders"
            value: Sync.folders.length + (Sync.paused ? " paused" : " up to date")
        }
        Repeater {
            model: root.moving
            Kv {
                required property var modelData
                label: modelData.id
                value: ((modelData.upItems > 0 ? "↑ " + modelData.upItems + " · " + Sync.fmtBytes(modelData.upBytes) + "  " : "")
                    + (modelData.downItems > 0 ? "↓ " + modelData.downItems + " · " + Sync.fmtBytes(modelData.downBytes) : "")).trim()
                valueColor: Theme.yellow
            }
        }
        Kv {
            visible: Home.backup !== null
            label: "This PC's backup"
            value: !Home.backup ? "" : Home.backup.running ? "running" : Home.backup.last > 0 ? Home.ago(Home.backup.last) + " ago" : "never"
        }
    }

    Column {
        width: parent.width
        visible: Home.tailnet !== null

        Head {
            glyph: "󰛳"; label: "Tailnet"
            status: Home.tailnet && !Home.tailnet.up ? "stopped" : Home.online + " of " + (Home.peers.length + 1) + " online"
            statusColor: Home.tailnet && !Home.tailnet.up ? Theme.red : Theme.dim
        }
        Repeater {
            model: Home.peers
            Kv {
                required property var modelData
                label: modelData.name
                dotColor: modelData.online ? Theme.green : Theme.rule
                value: modelData.online ? modelData.link : Home.ago(modelData.seen) + " ago"
                valueColor: Theme.dim
            }
        }
    }

    Row {
        spacing: Math.round(8 * Theme.s)

        Button {
            visible: Sync.state !== "off"
            width: Math.round(74 * Theme.s)
            label: Sync.paused ? "Resume" : "Pause"
            primary: Sync.paused
            onClicked: Sync.toggle()
        }
        Button {
            visible: Home.configured
            label: "SSH"
            onClicked: Home.openSsh()
        }
        Button {
            visible: Home.backup !== null && !Home.backup.running
            width: Math.round(74 * Theme.s)
            label: "Back up"
            onClicked: Home.backUp()
        }
        // Only when stuck: a normal sync needs no help.
        Button {
            visible: Sync.state === "offline" || Sync.state.startsWith("syncing") || Sync.state.startsWith("unsent")
            width: Math.round(74 * Theme.s)
            label: "Ask AI"
            onClicked: Sync.askClaude()
        }
    }
}

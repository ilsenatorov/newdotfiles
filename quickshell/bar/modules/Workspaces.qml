import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../.."
import "../../ui"

// Not ext-workspace-v1: its per-output groups never picked up the external monitor.
Item {
    id: root

    required property var screen

    // Hyprland reports leaving a submap as "submap global".
    property string submap: ""

    // Special workspaces have negative ids; only numbered ones get a pill.
    readonly property var sortedWorkspaces: Hyprland.workspaces.values
        .filter(w => w.id > 0 && w.monitor && root.screen && w.monitor.name === root.screen.name)
        .sort((a, b) => a.id - b.id)

    // Ids past the letter row fall back to the number.
    function keyLabel(ws: var): string {
        return ws.id >= 1 && ws.id <= Theme.wsKeys.length ? Theme.wsKeys[ws.id - 1] : ws.name;
    }

    implicitWidth: row.implicitWidth
    implicitHeight: Theme.barHeight

    // Delegates are rebuilt when a workspace comes or goes, so the highlight waits for a new pill to claim it.
    property Item activePill: null
    Binding {
        target: highlight
        when: root.activePill !== null
        restoreMode: Binding.RestoreNone
        property: "x"
        value: root.activePill ? row.x + root.activePill.x : 0
    }
    Binding {
        target: highlight
        when: root.activePill !== null
        restoreMode: Binding.RestoreNone
        property: "width"
        value: root.activePill ? root.activePill.width : 0
    }
    Rectangle {
        id: highlight
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.barHeight - Math.round(8 * Theme.s)
        radius: Math.round(6 * Theme.s)
        color: Colors.surface

        Behavior on x {
            NumberAnimation {
                duration: Theme.durRow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.easeOutQuint
            }
        }
        Behavior on width { NumberAnimation { duration: Theme.durHover } }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(2 * Theme.s)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth + Math.round(8 * Theme.s)
            height: Theme.barHeight - Math.round(8 * Theme.s)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: ""
            font.family: Theme.font
            font.pixelSize: Math.round(Theme.fsBar * 1.5)
            color: menuHover.containsMouse ? Colors.accent : Colors.purple

            MouseArea {
                id: menuHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["qs", "ipc", "call", "menu", "toggle", "hub"])
            }
        }

        Repeater {
            model: root.sortedWorkspaces

            Rectangle {
                id: ws
                required property var modelData

                width: map.implicitWidth + Math.round(6 * Theme.s)
                height: Theme.barHeight - Math.round(8 * Theme.s)
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                radius: Math.round(6 * Theme.s)
                color: "transparent"

                readonly property bool current: modelData.active
                onCurrentChanged: if (current) root.activePill = ws
                Component.onCompleted: if (current) root.activePill = ws
                Component.onDestruction: if (root.activePill === ws) root.activePill = null

                WorkspaceMap {
                    id: map
                    anchors.centerIn: parent
                    workspace: ws.modelData
                    active: ws.modelData.active
                    highlighted: hover.containsMouse
                }

                // Outlined so it stays legible on the solid focused-window cell.
                Text {
                    anchors.centerIn: map
                    text: root.keyLabel(ws.modelData)
                    font.family: Theme.font
                    font.pixelSize: Theme.fsBar
                    font.bold: true
                    style: Text.Outline
                    styleColor: Qt.rgba(Theme.windowShadow.r, Theme.windowShadow.g, Theme.windowShadow.b, 0.6)
                    color: ws.modelData.urgent ? Theme.red
                        : ws.modelData.active || hover.containsMouse ? Colors.accent : Theme.fg
                    opacity: ws.modelData.active || hover.containsMouse ? 0.8 : 0.55
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    onClicked: {
                        root.previewPill = null;
                        root.dispatch("hl.dsp.focus({workspace=" + ws.modelData.id + "})");
                    }
                    onEntered: root.hover(ws)
                    onExited: root.unhover(ws)
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.submap !== "" && root.submap !== "global"
            text: " " + root.submap
            height: Theme.barHeight - Math.round(8 * Theme.s)
            verticalAlignment: Text.AlignVCenter
            font.family: Theme.font
            font.pixelSize: Theme.fsBar
            color: Theme.yellow
        }
    }

    // Above the Repeater, to catch wheel events the pills' MouseAreas don't claim.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            const dir = wheel.angleDelta.y > 0 ? "e+1" : "e-1";
            root.dispatch("hl.dsp.focus({workspace='" + dir + "'})");
        }
    }

    // Not a shared hyprctl Process: that dropped wheel steps while one was still running.
    function dispatch(call: string): void {
        Hyprland.dispatch(call);
    }

    // ---- hover preview --------------------------------------------------
    property Item hoveredPill: null
    property Item previewPill: null
    // Keeps the closing preview's content while Reveal animates it out.
    property Item shownPill: null
    // mapToItem isn't a binding, so this is measured whenever the preview moves.
    property real previewX: 0
    onPreviewPillChanged: {
        if (!previewPill) return;
        shownPill = previewPill;
        previewX = Theme.barMarginSide + previewPill.mapToItem(null, previewPill.width / 2, 0).x;
    }

    function hover(pill: Item): void {
        hoveredPill = pill;
        closeDelay.stop();
        if (previewPill) previewPill = pill;
        else openDelay.restart();
    }
    function unhover(pill: Item): void {
        if (hoveredPill !== pill) return;
        hoveredPill = null;
        openDelay.stop();
        closeDelay.restart();
    }

    Timer {
        id: openDelay
        interval: 350
        onTriggered: root.previewPill = root.hoveredPill
    }
    // Bridges the gaps between pills, so the preview doesn't flicker shut.
    Timer {
        id: closeDelay
        interval: 120
        onTriggered: if (!root.hoveredPill) root.previewPill = null
    }

    // Not a PopupWindow: Hyprland routes the pointer to an open xdg_popup, so the pills would stop seeing hover.
    PanelWindow {
        id: preview

        readonly property var workspace: root.shownPill ? root.shownPill.modelData : null
        readonly property int mapH: Math.round(170 * Theme.s)

        screen: root.screen
        visible: previewReveal.live && root.shownPill !== null
        color: "transparent"
        mask: Region {}
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-panel"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors { top: true; left: true }
        margins {
            top: Theme.barHeight + Theme.barMarginTop * 2 - Theme.inset
            left: Math.max(0, root.previewX - preview.implicitWidth / 2)
        }

        implicitWidth: previewMap.implicitWidth + Math.round(24 * Theme.s) + Theme.inset * 2
        implicitHeight: previewCol.implicitHeight + Math.round(20 * Theme.s) + Theme.inset * 2

        Reveal {
            id: previewReveal
            anchors.fill: parent
            shown: root.previewPill !== null
            style: "drop"
            transformOrigin: Item.Top

            Surface {
                anchors.fill: parent
                anchors.margins: Theme.inset
            }

            Column {
                id: previewCol
                x: Theme.inset + Math.round(12 * Theme.s)
                y: Theme.inset + Math.round(10 * Theme.s)
                spacing: Math.round(8 * Theme.s)

                Row {
                    spacing: Math.round(8 * Theme.s)

                    Text {
                        text: "Workspace " + (preview.workspace ? root.keyLabel(preview.workspace) : "")
                        font.family: Theme.font
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Colors.accent
                    }
                    Text {
                        readonly property int n: preview.workspace ? preview.workspace.toplevels.values.length : 0
                        anchors.baseline: parent.children[0].baseline
                        text: n === 0 ? "empty" : n + (n === 1 ? " window" : " windows")
                        font.family: Theme.font
                        font.pixelSize: Theme.fsLabel - Math.round(2 * Theme.s)
                        color: Theme.dim
                    }
                }

                WorkspaceMap {
                    id: previewMap
                    workspace: preview.workspace
                    detailed: true
                    implicitHeight: preview.mapH
                }
            }
        }
    }

    // Polled as well as event-driven: Hyprland emits no event for a resize.
    readonly property var layoutEvents: [
        "openwindow", "closewindow", "movewindowv2", "changefloatingmode",
        "fullscreen", "activewindowv2", "workspacev2", "moveworkspacev2",
        "togglegroup", "moveintogroup", "moveoutofgroup", "pin", "minimized"
    ]

    Timer {
        id: refreshToplevels
        interval: 60
        onTriggered: Hyprland.refreshToplevels()
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: Hyprland.refreshToplevels()
    }

    Component.onCompleted: {
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "submap") root.submap = event.data;
            else if (root.layoutEvents.includes(event.name)) refreshToplevels.restart();
            // Quickshell credits workspacev2 to the focused monitor, wrong when a switch crosses monitors.
            if (["monitoraddedv2", "monitorremovedv2", "configreloaded", "workspacev2", "focusedmonv2"].includes(event.name))
                Hyprland.refreshMonitors();
        }
    }
}

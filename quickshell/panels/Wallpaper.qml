import QtQuick
import QtQml
import Quickshell
import ".."
import Quickshell.Io
import "../ui"

Item {
    id: root

    signal closeRequested

    // { label, key }: a path relative to the wallpaper dir, since subfolders can share a filename.
    property var items: []
    // key -> { thumb, colors }. Replaced, not mutated: QML doesn't notice in-place changes.
    property var palettes: ({})
    property string error: ""

    // Not Qt.resolvedUrl(): that gives a qrc: path, which Process can't run.
    readonly property string script: Quickshell.shellPath("../hypr/scripts/set-wallpaper.sh")

    readonly property var current: list.currentIndex >= 0 ? root.items[list.currentIndex] : null
    readonly property var currentPalette: root.current ? root.palettes[root.current.key] ?? null : null

    function apply(): void {
        if (!root.current)
            return;
        root.closeRequested();
        // --set takes the WALLDIR-relative path and does the rest.
        Quickshell.execDetached([root.script, "--set", root.current.key]);
    }

    function step(delta: int): void {
        const count = root.items.length;
        if (count > 0)
            list.currentIndex = (list.currentIndex + delta + count) % count;
    }

    Process {
        running: true
        command: [root.script, "--list"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.items = text.split("\n").filter(l => l.trim() !== "").map(l => ({
                            label: l,
                            key: l
                        }));
                if (root.items.length === 0)
                    root.error = "No wallpapers in ~/Pictures/Wallpapers";
                // The enforced highlight range derives currentIndex from a scroll position that means nothing yet.
                list.currentIndex = 0;
                list.positionViewAtBeginning();
            }
        }
    }

    // ---- palettes ---------------------------------------------------------
    // An uncached palette takes matugen ~0.4 s, so only the current slide and its neighbours are fetched.
    readonly property var wanted: {
        const out = [];
        if (list.currentIndex < 0)
            return out;
        for (const offset of [0, 1, -1]) {
            const i = list.currentIndex + offset;
            if (i < 0 || i >= root.items.length)
                continue;
            const key = root.items[i].key;
            if (!(key in root.palettes) && !out.includes(key))
                out.push(key);
        }
        return out;
    }

    function record(key: string, entry: var): void {
        const next = Object.assign({}, root.palettes);
        next[key] = entry;
        root.palettes = next;
    }

    Instantiator {
        model: root.wanted

        delegate: Process {
            id: paletteProc

            required property string modelData

            running: true
            command: [root.script, "--palette", paletteProc.modelData]

            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = text.split("\n").filter(l => l.trim() !== "");
                    root.record(paletteProc.modelData, lines.length > 1 ? {
                        thumb: lines[0],
                        colors: lines.slice(1)
                    } : null);
                }
            }

            // No output still counts as an answer, or `wanted` would keep asking.
            onExited: {
                if (!(paletteProc.modelData in root.palettes))
                    root.record(paletteProc.modelData, null);
            }
        }
    }

    // ---- input ------------------------------------------------------------
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
            root.step(1);
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
            root.step(-1);
        } else if (event.key === Qt.Key_Home) {
            list.currentIndex = 0;
        } else if (event.key === Qt.Key_End) {
            list.currentIndex = root.items.length - 1;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.apply();
        } else {
            return;
        }
        event.accepted = true;
    }

    focus: true

    // `focus: true` alone loses the race with the Loader.
    Component.onCompleted: root.forceActiveFocus()

    // Catches clicks outside the card.
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Surface {
        anchors.fill: card
    }

    Item {
        id: card

        anchors.centerIn: parent
        width: Math.min(Theme.menuWideW, root.width - Theme.inset * 2)
        height: Math.min(col.implicitHeight + Theme.pad, root.height - Theme.inset * 2)

        // Keeps clicks on the card from reaching the dismiss area.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: col

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.pad / 2
            spacing: Math.round(10 * Theme.s)

            Text {
                visible: root.items.length === 0
                width: col.width
                text: root.error !== "" ? root.error : "Loading wallpapers..."
                color: Theme.dim
                font.family: Theme.font
                font.pixelSize: Theme.fsValue
            }

            // ---- the slides --------------------------------------------
            ListView {
                id: list

                visible: root.items.length > 0
                width: col.width
                height: root.items.length > 0 ? Theme.wallSlideH : 0
                orientation: ListView.Horizontal
                model: root.items
                currentIndex: 0
                spacing: 0
                clip: true
                // A delegate is narrower than its picture, which is what tucks neighbours behind the current slide.
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (list.width - Theme.wallSlideStep) / 2
                preferredHighlightEnd: (list.width + Theme.wallSlideStep) / 2
                // Pictures overflow their delegate, so keep more alive or the edges pop in and out.
                cacheBuffer: Theme.wallSlideW * 2
                highlightMoveDuration: Theme.durFast
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: slide

                    required property int index
                    required property var modelData

                    readonly property bool isCurrent: slide.index === list.currentIndex
                    readonly property var entry: root.palettes[slide.modelData.key] ?? null

                    width: Theme.wallSlideStep
                    height: list.height

                    z: -Math.abs(slide.index - list.currentIndex)

                    scale: slide.isCurrent ? 1.0 : 0.82
                    opacity: slide.isCurrent ? 1.0 : 0.5

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.durFast
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durFast
                        }
                    }

                    Rectangle {
                        id: picture

                        anchors.centerIn: parent
                        width: Theme.wallSlideW
                        height: parent.height
                        radius: Theme.radius / 2
                        color: Theme.surface
                        border.width: 1
                        border.color: slide.isCurrent ? Colors.accent : Theme.rule
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: slide.entry ? "file://" + slide.entry.thumb : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            // Decode at the drawn size: full 4K images would take hundreds of MB.
                            sourceSize.width: Theme.wallSlideW
                            sourceSize.height: Theme.wallSlideH
                        }
                    }

                    MouseArea {
                        // On the picture, not the delegate: a neighbour's visible part is outside its delegate.
                        anchors.fill: picture
                        onClicked: {
                            if (slide.isCurrent)
                                root.apply();
                            else
                                list.currentIndex = slide.index;
                        }
                    }
                }
            }

            // ---- the colourbar -----------------------------------------
            // In the order --palette prints them.
            Item {
                visible: root.items.length > 0
                width: col.width
                height: Theme.wallSwatchH

                Row {
                    id: bar

                    // Not `children`: that includes the Repeater itself.
                    readonly property var swatches: root.currentPalette ? root.currentPalette.colors : []

                    anchors.centerIn: parent
                    width: Theme.wallSlideW
                    height: parent.height
                    spacing: Math.round(4 * Theme.s)

                    Repeater {
                        model: bar.swatches

                        Rectangle {
                            required property var modelData

                            width: (bar.width - bar.spacing * (bar.swatches.length - 1)) / bar.swatches.length
                            height: bar.height
                            radius: Math.round(3 * Theme.s)
                            color: modelData
                        }
                    }
                }

                Text {
                    readonly property bool answered: root.current ? (root.current.key in root.palettes) : false

                    anchors.centerIn: parent
                    visible: !root.currentPalette
                    text: answered ? "no palette for this file" : "reading colours..."
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fsLabel
                }
            }

            // ---- name and position --------------------------------------
            Item {
                visible: root.items.length > 0
                width: col.width
                height: Theme.fsValue + Math.round(6 * Theme.s)

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - counter.width - Math.round(12 * Theme.s)
                    text: root.current ? root.current.label : ""
                    elide: Text.ElideMiddle
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fsValue
                }

                Text {
                    id: counter

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (list.currentIndex + 1) + " / " + root.items.length
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fsValue
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../.."

// activelayout only fires on a change, so the startup layout is read once from hyprctl.
Text {
    id: root

    property string layout: ""

    text: " " + shortName(layout)
    height: Theme.barHeight
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.font
    font.pixelSize: Theme.fsBar
    color: Theme.blueGray

    // "English (US)" -> "us", "English (Graphite)" -> "gr"
    function shortName(name: string): string {
        const m = /\(([^)]+)\)/.exec(name);
        return (m ? m[1] : name).slice(0, 2).toLowerCase();
    }

    Process {
        id: devicesProc
        command: ["hyprctl", "-j", "devices"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.sample(JSON.parse(text));
                } catch (e) {}
            }
        }
    }

    Component.onCompleted: devicesProc.running = true

    // Unplugging a graphite keyboard sends no event.
    Timer {
        interval: 5000
        repeat: true
        running: /graphite/i.test(root.layout)
        onTriggered: devicesProc.running = true
    }

    function sample(d: var): void {
        const keyboards = d && d.keyboards ? d.keyboards : [];
        if (keyboards.length === 0 || keyboards.some(k => k.active_keymap === root.layout)) return;
        // `main` is the keyboard last typed on; none is marked on some setups.
        const kb = keyboards.filter(k => k.main === true)[0] ?? keyboards[0];
        if (kb.active_keymap) root.layout = kb.active_keymap;
    }

    // A plain hyprctl request, not a dispatcher, so the Lua config doesn't mangle it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => Quickshell.execDetached(["hyprctl", "switchxkblayout", "current",
            mouse.button === Qt.RightButton ? "prev" : "next"])
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") {
                const parts = event.data.split(",");
                root.layout = parts[parts.length - 1] ?? "";
            }
        }
    }
}

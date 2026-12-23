import QtQuick
import Quickshell
import ".."
import Quickshell.Io
import "../ui"

Picker {
    id: root

    placeholder: "Clipboard · Delete removes selected"
    deletable: true
    cardWidth: Theme.menuW
    items: []
    emptyText: "No clipboard history -- is cliphist installed?"

    Process {
        id: listProc
        running: true
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                // "<id>\t<preview>"; cliphist decode reads the id off the front, so the whole line is the key.
                root.items = text.split("\n").filter(l => l.trim() !== "").map(l => ({
                            label: l.replace(/^\s*\d+\s*\t/, ""),
                            key: l
                        }));
            }
        }
    }

    Process {
        id: deleteProc
        stderr: StdioCollector { id: deleteError; waitForEnd: true }
        onExited: exitCode => {
            if (exitCode === 0) listProc.running = true;
            else Quickshell.execDetached(["notify-send", "Clipboard deletion failed", deleteError.text.trim()]);
        }
    }

    onDeleteRequested: item => {
        if (deleteProc.running) return;
        deleteProc.command = ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "delete", item.key];
        deleteProc.running = true;
    }

    onAccepted: item => {
        root.closeRequested();
        // As an argv entry: clipboard text is arbitrary and will contain quotes.
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | cliphist decode | wl-copy', "sh", item.key]);
    }
}

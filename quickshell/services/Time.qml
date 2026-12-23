pragma Singleton

import QtQuick
import Quickshell

// Not SystemClock: at the DST fall-back its Minutes precision spun at 1 ms for the whole repeated hour.
Singleton {
    id: root
    property date now: new Date()
    readonly property string hh: Qt.formatDateTime(now, "HH")
    readonly property string mm: Qt.formatDateTime(now, "mm")

    // Capped at 10 s: QTimer stops during suspend, so an uncapped wait shows a stale minute after resume.
    function wait(): int {
        return Math.min(10000, 60000 - Date.now() % 60000 + 50);
    }

    Timer {
        id: tick
        running: true
        interval: root.wait()
        onTriggered: {
            const d = new Date();
            // only on a new minute, so bindings on `now` don't churn every 10s
            if (Math.floor(d.getTime() / 60000) !== Math.floor(root.now.getTime() / 60000))
                root.now = d;
            tick.interval = root.wait();
            tick.start();
        }
    }
}

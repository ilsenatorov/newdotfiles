pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Only Claude Code can refresh its token, so failures are normal: keep the last numbers and mark them stale.
Singleton {
    id: root

    property real fiveHour: -1   // percent, -1 = never fetched
    property real sevenDay: -1
    // When each window resets, ms epoch; 0 if the API did not say.
    property real fiveHourReset: 0
    property real sevenDayReset: 0
    property bool stale: false

    readonly property bool valid: fiveHour >= 0

    readonly property string text: valid
        ? "5H " + Math.round(fiveHour) + "%  ·  7D " + Math.round(sevenDay) + "%"
        : "--"

    // V4's Date.parse rejects the API's microsecond fractions.
    function parseTime(iso: var): real {
        if (typeof iso !== "string") return 0;
        return Date.parse(iso.replace(/\.\d+/, "")) || 0;
    }

    Process {
        id: proc
        command: [Qt.resolvedUrl("../scripts/claude-usage.sh").toString().replace("file://", "")]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.five_hour === undefined) { root.stale = true; return; }
                    root.fiveHour = d.five_hour.utilization;
                    root.sevenDay = d.seven_day ? d.seven_day.utilization : 0;
                    root.fiveHourReset = root.parseTime(d.five_hour.resets_at);
                    root.sevenDayReset = root.parseTime(d.seven_day?.resets_at);
                    root.stale = false;
                } catch (e) {
                    root.stale = true;
                }
            }
        }
    }

    // local.conf's SVC_CLAUDE_USAGE=0 stops this timer outright.
    Timer {
        running: Local.svcClaudeUsage
        repeat: true
        triggeredOnStart: true
        interval: 300000 // 5 min
        onTriggered: proc.running = true
    }
}

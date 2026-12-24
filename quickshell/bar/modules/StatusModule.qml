import QtQuick
import "../.."
import "../../services"

Row {
    id: root

    // Read by bar/ModuleRow.qml to hide the whole entry.
    readonly property bool shown: Caffeine.enabled || Recorder.recording || Home.shown
    signal homeRequested

    height: Theme.barHeight
    spacing: Math.round(8 * Theme.s)

    // Dim: all well. Yellow: syncing, with the size left to download. Red: the worst problem.
    Text {
        visible: Home.shown
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.font
        font.pixelSize: Theme.fsBar
        readonly property var problem: Home.problems[0] ?? null
        text: "󰋜" + (problem ? " " + problem.short : Sync.paused ? " 󰏤" : "")
            + (Sync.syncing && Sync.downBytes > 0 ? " " + Sync.label : "")
        color: problem ? Theme.red : Sync.syncing ? Theme.yellow : Theme.blueGray

        Behavior on color { ColorAnimation { duration: Theme.durFade } }

        // Left: details panel. Right: pause / resume sync.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? Sync.toggle() : root.homeRequested()
        }
    }

    Text {
        visible: Recorder.recording
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.font
        font.pixelSize: Theme.fsBar
        text: "● " + Recorder.elapsedText()
        color: Theme.red

        SequentialAnimation on opacity {
            running: Recorder.recording
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Recorder.stop()
        }
    }

    Text {
        visible: Caffeine.enabled
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.font
        font.pixelSize: Theme.fsBar
        text: "󰅶"
        color: Theme.yellow

        MouseArea {
            anchors.fill: parent
            onClicked: Caffeine.toggle()
        }
    }
}

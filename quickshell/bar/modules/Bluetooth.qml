import QtQuick
import "../.."
import "../../services"

Text {
    id: root

    signal clicked

    // Only while something is connected; SUPER+T b opens the page otherwise.
    readonly property bool shown: Bt.anyConnected

    height: Theme.barHeight
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.font
    font.pixelSize: Theme.fsBar
    text: "󰂱" + (Bt.connectedDevices.length > 1 ? " " + Bt.connectedDevices.length : "")
    color: Bt.discovering ? Colors.purple : Colors.blue

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}

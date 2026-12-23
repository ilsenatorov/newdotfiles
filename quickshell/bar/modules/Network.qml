import QtQuick
import "../.."
import "../../services"

Text {
    id: root

    signal clicked

    height: Theme.barHeight
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.font
    font.pixelSize: Theme.fsBar

    text: {
        if (Net.wired) return "󰈀";
        if (Net.wifiConnected) return Net.signalGlyph(Net.signalStrength);
        if (!Net.wifiHardwareEnabled) return "󰤮";
        return "󰖪";
    }

    color: Net.connected ? Colors.purple : Theme.orange

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}

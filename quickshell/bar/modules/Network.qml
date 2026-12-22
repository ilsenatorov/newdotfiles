import QtQuick
import "../.."
import "../../services"

// Link glyph: ethernet plug when wired, signal bars on wifi; names are in the panel. Replaces waybar's network#wired
// and network#wireless modules with a single module over the Net service.
// Click opens the Network panel.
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

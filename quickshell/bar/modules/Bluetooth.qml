import QtQuick
import "../.."
import "../../services"

// Ported from waybar's native bluetooth module -- same Material Design glyph
// set (chosen there because MD has a real crossed-out icon FontAwesome
// lacks). Click opens the Bluetooth
// panel (replaces rofi-bluetooth).
Text {
    id: root

    signal clicked

    // Only while something is connected; SUPER+T b opens the page otherwise.
    readonly property bool shown: Bt.anyConnected

    height: Theme.barHeight
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.font
    font.pixelSize: Theme.fsBar
    text: {
        if (!Bt.available) return "󰂲";
        if (!Bt.powered) return "󰂲";
        if (Bt.anyConnected) return "󰂱" + (Bt.connectedDevices.length > 1 ? " " + Bt.connectedDevices.length : "");
        return "󰂯";
    }

    color: {
        if (!Bt.available || !Bt.powered) return Theme.rule;
        if (Bt.discovering) return Colors.purple;
        if (Bt.anyConnected) return Colors.blue;
        return Theme.blueGray;
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}

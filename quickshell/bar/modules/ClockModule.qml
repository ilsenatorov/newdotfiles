import QtQuick
import "../.."
import "../../services"

Text {
    id: root

    signal calendarRequested

    height: Theme.barHeight
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.font
    font.pixelSize: Theme.fsBar
    color: Colors.accent
    text: " " + Qt.formatDateTime(Time.now, "ddd dd MMM HH:mm")

    MouseArea {
        anchors.fill: parent
        onClicked: root.calendarRequested()
    }
}

import QtQuick
import ".."

// "Label ........ value" across the full width.
Item {
    id: root

    property string label
    property string value
    property color valueColor: Theme.fg
    property color dotColor: "transparent"
    readonly property bool dotted: dotColor.a > 0

    width: parent ? parent.width : 0
    implicitHeight: Math.round(22 * Theme.s)

    Rectangle {
        id: dot
        visible: root.dotted
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(8 * Theme.s)
        height: width
        radius: width / 2
        color: root.dotColor
    }
    Text {
        anchors.left: parent.left
        anchors.leftMargin: root.dotted ? Math.round(16 * Theme.s) : 0
        anchors.right: val.left
        anchors.rightMargin: Math.round(8 * Theme.s)
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: root.dotted ? Theme.fg : Theme.dim
        elide: Text.ElideRight
        font.family: Theme.font
        font.pixelSize: Math.round(13 * Theme.s)
    }
    Text {
        id: val
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.value
        color: root.valueColor
        font.family: Theme.font
        font.pixelSize: Math.round(13 * Theme.s)
    }
}

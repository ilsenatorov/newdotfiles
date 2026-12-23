import QtQuick
import ".."

Item {
    id: root

    property string label
    property color labelColor: Theme.dim
    property real value: 0              // 0..1
    property color barColor: Colors.accent
    property string caption
    property color captionColor: Theme.fg

    property int labelWidth: Math.round(46 * Theme.s)
    property int captionWidth: Math.round(54 * Theme.s)
    property real thickness: Math.round(6 * Theme.s)

    implicitHeight: Math.round(22 * Theme.s)

    Rectangle {
        id: rowBg
        anchors.fill: parent
        anchors.leftMargin: Math.round(-6 * Theme.s)
        anchors.rightMargin: Math.round(-6 * Theme.s)
        radius: Math.round(6 * Theme.s)
        color: Colors.surface
        opacity: hover.hovered ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
    }

    Rectangle {
        anchors.left: rowBg.left
        anchors.top: rowBg.top
        anchors.bottom: rowBg.bottom
        width: Math.round(3 * Theme.s)
        radius: 1.5
        color: Colors.accent
        opacity: hover.hovered ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
    }

    Text {
        id: lbl
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: root.labelWidth
        text: root.label
        color: hover.hovered ? Theme.fg : root.labelColor
        font.family: Theme.font
        font.pixelSize: Math.round(13 * Theme.s)
        elide: Text.ElideRight

        Behavior on color { ColorAnimation { duration: Theme.durFast } }
    }

    Text {
        id: cap
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.captionWidth
        horizontalAlignment: Text.AlignRight
        text: root.caption
        color: root.captionColor
        font.family: Theme.font
        font.pixelSize: Math.round(13 * Theme.s)
    }

    Rectangle {
        id: track
        anchors.left: lbl.right
        anchors.leftMargin: Math.round(6 * Theme.s)
        anchors.right: cap.left
        anchors.rightMargin: Math.round(8 * Theme.s)
        anchors.verticalCenter: parent.verticalCenter
        height: root.thickness
        radius: height / 2
        color: Theme.track

        Rectangle {
            height: parent.height
            radius: height / 2
            width: parent.width * Math.max(0, Math.min(1, root.value))
            visible: width > 0.5
            color: root.barColor

            Behavior on width {
                NumberAnimation {
                    duration: Theme.durBar
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.easeOutQuint
                }
            }
            Behavior on color { ColorAnimation { duration: Theme.durHover } }
        }
    }

    HoverHandler { id: hover }
}

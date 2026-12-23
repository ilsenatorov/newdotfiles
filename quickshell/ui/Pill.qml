import QtQuick
import ".."

Row {
    id: root

    default property alias content: inner.children
    property int spacing_: Theme.barPillGap

    height: Theme.barHeight

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: inner.implicitWidth + Theme.barPillPadH * 2
        height: parent.height
        radius: Theme.radius
        color: Theme.barPill
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Theme.durRow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.easeOutQuint
            }
        }

        Row {
            id: inner
            anchors.centerIn: parent
            spacing: root.spacing_
        }
    }
}

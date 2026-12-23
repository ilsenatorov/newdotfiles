import QtQuick
import QtQuick.Effects
import ".."

// Declare it before the content: a shadow sourced from the content would render it twice.
Item {
    id: root

    property real topRadius: Theme.radius
    property real bottomRadius: Theme.radius

    Rectangle {
        id: bg

        anchors.fill: parent
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
        color: Theme.windowSurface
        border.width: Theme.windowBorderW
        border.color: Theme.windowBorder
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        source: bg
        anchors.fill: bg
        shadowEnabled: true
        shadowColor: Theme.windowShadow
        shadowBlur: 0.7
        shadowVerticalOffset: 4
        shadowOpacity: 0.6
    }
}

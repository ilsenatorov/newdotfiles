import QtQuick
import ".."

// Bind a window's `visible` and Loader to `live`, so content stays mapped until the exit motion ends.
Item {
    id: root

    property bool shown: false
    property string style: "pop"

    property real progress: shown ? 1 : 0

    readonly property bool live: shown || progress > 0

    Behavior on progress {
        NumberAnimation {
            duration: root.style === "morph" ? (root.shown ? Theme.durMorphIn : Theme.durMorphOut)
                : root.shown ? (root.style === "drop" ? Theme.durRow : Theme.durFade) : Theme.durFast
            easing.type: root.style === "morph" ? Easing.Linear
                : root.shown && root.style === "pop" ? Easing.OutBack : Easing.BezierSpline
            easing.overshoot: 1.2
            easing.bezierCurve: root.shown ? Theme.easeOutQuint : [0.4, 0.0, 1.0, 1.0, 1.0, 1.0]
        }
    }

    // Fades fast: Hyprland only blurs above ignore_alpha (0.2), and a slow fade shows the blur snapping on.
    opacity: style === "morph" ? 1 : Math.min(1, Math.max(0, progress * 2.5))

    scale: style === "morph" ? 1 : (style === "drop" ? 0.95 : 0.94) + (style === "drop" ? 0.05 : 0.06) * progress

    transform: Translate {
        y: root.style === "drop" ? -10 * (1 - root.progress) : 0
    }
}

import QtQuick
import QtQuick.Shapes
import ".."

// Opens as a droplet hanging from its bar module; `reveal` is linear in time, the easing is in the phase maths.
Item {
    id: root

    default property alias content: body.children
    property string title: ""
    readonly property alias card: card

    property real reveal: 1
    // See Bar.originFromRight; -1 hangs the drop near the card's right end.
    property real originFromRight: -1

    implicitWidth: Theme.panelW + Theme.inset + Theme.barMarginSide
    implicitHeight: col.implicitHeight + Math.round(24 * Theme.s) + Theme.inset * 2

    Item {
        id: card

        anchors.fill: parent
        anchors.topMargin: Theme.inset
        anchors.leftMargin: Theme.inset
        anchors.bottomMargin: Theme.inset
        anchors.rightMargin: Theme.barMarginSide

        // ---- droplet geometry, in card coordinates -----------------------
        readonly property real barY: -Theme.barMarginTop
        readonly property real dropW: 38 * Theme.s
        readonly property real dropH: 54 * Theme.s
        readonly property real neckHalf: 7 * Theme.s

        // Kept in from the corners, so the neck always lands on the flat top.
        readonly property real ox: {
            const want = root.originFromRight >= 0
                ? card.width - (root.originFromRight - Theme.barMarginSide)
                : card.width - 48 * Theme.s;
            const edge = Theme.radius + card.dropW / 2 + 2;
            return Math.max(edge, Math.min(card.width - edge, want));
        }

        // a: the drop forms and stretches (0..0.3). b: it lets go and spreads into the card (0.3..1).
        readonly property real split: 0.3
        readonly property real a: Math.min(1, root.reveal / split)
        readonly property real b: Math.max(0, (root.reveal - split) / (1 - split))

        function easeOutCubic(t: real): real { return 1 - Math.pow(1 - t, 3); }
        // The overshoot past 1 is the wobble.
        function spring(t: real, k: real, w: real): real {
            return t >= 1 ? 1 : 1 - Math.exp(-k * t) * Math.cos(w * t);
        }
        function lerp(x: real, y: real, t: real): real { return x + (y - x) * t; }

        readonly property real ea: easeOutCubic(a)
        // Both are capped below, so the overshoot stays inside the window's shadow headroom.
        readonly property real sw: spring(b, 7, 6)
        readonly property real sh: spring(b, 6, 8.5)

        readonly property real curW: b > 0 ? 0 : lerp(12 * Theme.s, dropW, ea)
        readonly property real blobLeft: b > 0 ? Math.max(-Theme.inset + 2, lerp(ox - dropW / 2, 0, sw)) : ox - curW / 2
        readonly property real blobRight: b > 0 ? Math.min(card.width + 3, lerp(ox + dropW / 2, card.width, sw)) : ox + curW / 2
        readonly property real blobTop: b > 0 ? lerp(barY, 0, easeOutCubic(Math.min(1, b * 1.6))) : barY
        readonly property real blobBottom: b > 0
            ? Math.min(card.height + Theme.inset - 2, lerp(barY + dropH, card.height, sh))
            : barY + lerp(2, dropH, ea)

        // Flat top while stuck to the bar, rounding off as it detaches.
        readonly property real topR: b > 0 ? lerp(0, Theme.radius, Math.min(1, b * 2)) : 0
        readonly property real botR: b > 0 ? lerp(dropW / 2, Theme.radius, Math.min(1, b * 1.5)) : Math.min(curW / 2, (blobBottom - blobTop) / 2)

        readonly property real pinch: easeOutCubic(Math.min(1, b / 0.45))
        readonly property real flare: 7 * Theme.s * ea * (1 - pinch)
        readonly property real waist: neckHalf * (1 - pinch)
        readonly property real neckOpacity: b < 0.35 ? 1 : Math.max(0, 1 - (b - 0.35) / 0.15)

        readonly property real contentOpacity: Math.max(0, Math.min(1, (root.reveal - 0.62) / 0.3))

        Surface {
            x: card.blobLeft
            y: card.blobTop
            width: Math.max(0, card.blobRight - card.blobLeft)
            height: Math.max(0, card.blobBottom - card.blobTop)
            topRadius: card.topR
            bottomRadius: card.botR
            visible: root.reveal > 0
        }

        // Overlaps the blob by 2px, so its border doesn't cut a line through the joint.
        Shape {
            anchors.fill: parent
            visible: root.reveal > 0 && card.neckOpacity > 0
            opacity: card.neckOpacity
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                id: neck
                strokeWidth: -1
                fillColor: Theme.windowSurface

                readonly property real top: card.barY
                readonly property real bot: Math.max(card.blobTop, card.barY) + 3
                readonly property real half: Math.min(card.neckHalf, (card.blobRight - card.blobLeft) / 2)
                readonly property real topHalf: half + card.flare
                readonly property real waist: Math.min(half, card.waist)

                startX: card.ox - topHalf
                startY: top

                PathCubic {
                    x: card.ox - neck.half
                    y: neck.bot
                    control1X: card.ox - neck.waist
                    control1Y: neck.top
                    control2X: card.ox - neck.waist
                    control2Y: neck.bot
                }
                PathLine {
                    x: card.ox + neck.half
                    y: neck.bot
                }
                PathCubic {
                    x: card.ox + neck.topHalf
                    y: neck.top
                    control1X: card.ox + neck.waist
                    control1Y: neck.bot
                    control2X: card.ox + neck.waist
                    control2Y: neck.top
                }
            }
        }

        Item {
            id: clipper

            x: Math.max(0, card.blobLeft)
            y: Math.max(0, card.blobTop)
            width: Math.max(0, Math.min(card.width, card.blobRight) - x)
            height: Math.max(0, Math.min(card.height, card.blobBottom) - y)
            clip: root.reveal < 1
            opacity: card.contentOpacity

            Column {
                id: col
                x: Math.round(12 * Theme.s) - clipper.x
                y: Math.round(12 * Theme.s) - clipper.y
                width: card.width - Math.round(24 * Theme.s)
                spacing: Math.round(10 * Theme.s)

                Text {
                    id: header
                    text: root.title
                    visible: root.title !== ""
                    font.family: Theme.font
                    font.pixelSize: Theme.fsLabel
                    font.bold: true
                    color: Theme.fg
                }

                Column {
                    id: body
                    width: col.width
                    spacing: Math.round(8 * Theme.s)
                }
            }
        }
    }
}

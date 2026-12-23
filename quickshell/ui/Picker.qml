import QtQuick
import Quickshell
import ".."

Item {
    id: root

    // ---- in ----
    // { label, sublabel?, icon? (XDG name), glyph?, key? }; `key` is handed back untouched on `accepted`.
    property var items: []
    property string placeholder: ""
    property bool showIcons: false
    property bool deletable: false
    // a => -
    property bool searchable: true
    property int cardWidth: Theme.menuW
    property string emptyText: "No matches"
    // function(items, query) -> items, instead of filter() below.
    property var filterFn: null
    property string initialQuery: ""
    property int initialIndex: 0
    property alias currentIndex: list.currentIndex
    // >= 0: hang the card this far down instead of centring it, so the input stays put as results change.
    property real topPin: -1
    readonly property real cardRoom: root.topPin >= 0 ? root.height - root.topPin - Theme.inset : root.height - Theme.inset * 2

    // ---- out ----
    signal accepted(var item)
    signal deleteRequested(var item)
    signal closeRequested
    // The user typed (not emitted for initialQuery).
    signal queryEdited(string text)

    readonly property var filtered: root.filterFn ? root.filterFn(root.items, input.text) : root.filter(root.items, input.text)

    // Only rows created while opening play the cascade, not ones re-filtered by typing.
    property bool intro: true
    Timer {
        running: true
        interval: 250
        onTriggered: root.intro = false
    }

    function filter(list: var, query: string): var {
        if (!list)
            return [];
        const q = query.trim().toLowerCase();
        if (q === "")
            return list;
        return list.filter(it => (String(it.label ?? "").toLowerCase().includes(q) || String(it.sublabel ?? "").toLowerCase().includes(q)));
    }

    function setQuery(text: string): void {
        input.text = text;
    }

    function acceptCurrent(): void {
        const item = list.currentIndex >= 0 ? root.filtered[list.currentIndex] : null;
        if (item)
            root.accepted(item);
    }

    function handleKey(event: var): void {
        const count = root.filtered.length;
        // Unaccepted Esc falls through to shell.qml, which closes or steps back.
        if (event.key === Qt.Key_Escape) {
            // Esc clears a typed query first.
            if (root.searchable && input.text !== "") {
                input.text = "";
                event.accepted = true;
            }
            return;
        } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier))) {
            if (count > 0)
                list.currentIndex = (list.currentIndex + 1) % count;
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier))) {
            if (count > 0)
                list.currentIndex = (list.currentIndex - 1 + count) % count;
            event.accepted = true;
        } else if (event.key === Qt.Key_Delete && root.deletable) {
            const item = root.filtered[list.currentIndex];
            if (item) root.deleteRequested(item);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.acceptCurrent();
            event.accepted = true;
        }
    }

    // Only on a query change: when the items themselves update, the cursor stays put.
    function queryChanged(): void {
        list.currentIndex = root.filtered.length > 0 ? 0 : -1;
        if (!root.applyingInitial)
            root.queryEdited(input.text);
    }
    onFilteredChanged: {
        const n = root.filtered.length;
        if (list.currentIndex >= n) list.currentIndex = n - 1;
        else if (list.currentIndex < 0 && n > 0) list.currentIndex = 0;
    }
    property bool applyingInitial: false

    // The window stays at its largest and the card resizes: resizing a layer surface per keystroke makes it jump.
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Surface {
        anchors.fill: card
    }

    Item {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: root.topPin >= 0 ? undefined : parent.verticalCenter
        anchors.top: root.topPin >= 0 ? parent.top : undefined
        anchors.topMargin: Math.max(0, root.topPin)
        width: root.cardWidth
        height: Math.min(col.implicitHeight + Theme.pad, root.cardRoom)

        // Swallow clicks, so only the empty space around the card dismisses.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: col

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.pad / 2
            spacing: Math.round(8 * Theme.s)

            Rectangle {
                id: inputBox

                visible: root.searchable
                height: root.searchable ? input.implicitHeight + Math.round(16 * Theme.s) : 0
                width: col.width
                radius: Theme.radius / 2
                color: Theme.surface
                border.width: 1
                border.color: input.activeFocus ? Colors.accent : Theme.rule

                Text {
                    visible: input.text === ""
                    text: root.placeholder
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fsValue
                    anchors.left: parent.left
                    anchors.leftMargin: Math.round(10 * Theme.s)
                    anchors.verticalCenter: parent.verticalCenter
                }

                TextInput {
                    id: input

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Math.round(10 * Theme.s)
                    anchors.rightMargin: Math.round(10 * Theme.s)
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Theme.font
                    font.pixelSize: Theme.fsValue
                    color: Theme.fg
                    clip: true

                    Keys.onPressed: event => root.handleKey(event)
                    onTextChanged: root.queryChanged()
                }
            }

            Text {
                visible: root.filtered.length === 0
                width: col.width
                text: root.emptyText
                color: Theme.dim
                font.family: Theme.font
                font.pixelSize: Theme.fsValue
            }

            ListView {
                id: list

                width: col.width
                // Snapped down to whole rows, so a capped list never slices one in half.
                readonly property int avail: root.cardRoom - (root.searchable ? inputBox.height + col.spacing : 0) - Theme.pad
                height: Math.min(contentHeight, Math.max(1, Math.floor(avail / Theme.menuRowH)) * Theme.menuRowH)
                visible: root.filtered.length > 0
                clip: true
                model: root.filtered
                currentIndex: 0
                highlightMoveDuration: Theme.durFast
                boundsBehavior: Flickable.StopAtBounds
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: 0
                preferredHighlightEnd: height

                delegate: Rectangle {
                    id: row

                    required property int index
                    required property var modelData

                    width: list.width
                    height: Theme.menuRowH
                    radius: Theme.radius / 2
                    color: row.index === list.currentIndex ? Colors.surface : "transparent"

                    transform: Translate { id: rowShift }
                    Component.onCompleted: {
                        if (root.intro && row.index < 10)
                            rowIn.start();
                    }

                    SequentialAnimation {
                        id: rowIn

                        ScriptAction {
                            script: {
                                row.opacity = 0;
                                rowShift.y = 6;
                            }
                        }
                        PauseAnimation { duration: row.index * 18 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: row
                                property: "opacity"
                                to: 1
                                duration: Theme.durRow
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.easeOutQuint
                            }
                            NumberAnimation {
                                target: rowShift
                                property: "y"
                                to: 0
                                duration: Theme.durRow
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.easeOutQuint
                            }
                        }
                    }

                    Rectangle {
                        width: Math.round(3 * Theme.s)
                        height: parent.height - Math.round(8 * Theme.s)
                        radius: Math.round(2 * Theme.s)
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        color: Colors.accent
                        visible: row.index === list.currentIndex
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(10 * Theme.s)
                        anchors.rightMargin: root.deletable ? 40 : 10
                        spacing: Math.round(8 * Theme.s)

                        Text {
                            id: glyph

                            visible: glyph.text !== ""
                            text: row.modelData.glyph ?? ""
                            width: glyph.visible ? Theme.menuIconSize : 0
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Theme.font
                            font.pixelSize: Theme.fsValue
                            color: row.index === list.currentIndex ? Colors.accent : Theme.dim
                        }

                        Image {
                            id: rowIcon
                            visible: root.showIcons && !!row.modelData.icon
                            width: rowIcon.visible ? Theme.menuIconSize : 0
                            height: Theme.menuIconSize
                            anchors.verticalCenter: parent.verticalCenter
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            // `true` returns "" for a missing icon instead of warning.
                            source: rowIcon.visible ? Quickshell.iconPath(row.modelData.icon, true) : ""
                        }

                        Text {
                            width: parent.width - (rowIcon.visible ? Theme.menuIconSize + Math.round(8 * Theme.s) : 0) - (glyph.visible ? glyph.width + Math.round(8 * Theme.s) : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.sublabel ? row.modelData.label + "   " + row.modelData.sublabel : row.modelData.label
                            elide: Text.ElideRight
                            color: row.index === list.currentIndex ? Colors.accent : Theme.fg
                            font.family: Theme.font
                            font.pixelSize: Theme.fsValue
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            list.currentIndex = row.index;
                            root.acceptCurrent();
                        }
                    }

                    Text {
                        visible: root.deletable
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(36 * Theme.s)
                        height: parent.height
                        text: "×"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.red
                        font.pixelSize: Theme.fsValue

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.deleteRequested(row.modelData)
                        }
                    }
                }
            }
        }
    }

    // A Loader can settle the focus chain before this item exists, so `focus: true` alone loses the race.
    Component.onCompleted: {
        // Read both first: setting the text moves the cursor, which a caller may bind initialIndex to.
        const q = root.initialQuery;
        const idx = root.initialIndex;
        if (q !== "") {
            root.applyingInitial = true;
            input.text = q;
            root.applyingInitial = false;
        }
        if (idx > 0)
            list.currentIndex = Math.min(idx, root.filtered.length - 1);
        if (root.searchable)
            input.forceActiveFocus();
        else
            root.forceActiveFocus();
    }

    focus: !root.searchable
    Keys.onPressed: event => root.handleKey(event)
}

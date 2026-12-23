import QtQuick
import ".."
import "../ui"

Row {
    id: root

    required property var names
    required property var registry
    spacing: Theme.barPillGap

    // Drops retired modules a stale local.conf still lists.
    readonly property var known: names.filter(n => registry[n] !== undefined)

    function find(name: string): var {
        for (let i = 0; i < rep.count; i++) {
            if (root.known[i] === name) {
                const row = rep.itemAt(i);
                return row ? row.children[1].item : null;
            }
        }
        return null;
    }

    Repeater {
        id: rep
        model: root.known
        // `shown`, not `visible`: that reads false inside a hidden Row, so the entry could never come back.
        delegate: Row {
            spacing: root.spacing
            visible: loader.item && loader.item.shown !== undefined ? loader.item.shown : true
            Sep { visible: index > 0 }
            Loader { id: loader; sourceComponent: root.registry[modelData] }
        }
    }
}

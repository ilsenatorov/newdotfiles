import QtQuick
import Quickshell
import ".."
import "../services"
import "../ui"

Picker {
    id: root

    searchable: false
    cardWidth: Theme.menuNarrowW

    items: Power.items

    onAccepted: item => {
        root.closeRequested();
        Power.run(item.key);
    }
}

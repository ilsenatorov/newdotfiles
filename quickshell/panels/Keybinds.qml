import QtQuick
import ".."
import "../services"
import "../ui"

// Read-only: most binds are Lua closures, which hyprctl can't re-run.
Picker {
    id: root

    placeholder: "Keybinds · type to search"
    cardWidth: Theme.menuW
    emptyText: "No keybinds reported by hyprctl"
    items: KeybindList.items

    Component.onCompleted: KeybindList.refresh()

    onAccepted: root.closeRequested()
}

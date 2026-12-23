import QtQuick
import "../services"
import ".."

// `tracked` appends: the newest is at the bottom and overflow hides the oldest.
Column {
    id: root

    spacing: Theme.notifMargin

    Repeater {
        model: Notifications.tracked

        NotificationPopup {
            required property var modelData
            required property int index
            notification: modelData
            visible: index >= Notifications.tracked.values.length - Theme.notifMaxVisible
            onDismissAll: Notifications.dismissAll()
        }
    }
}

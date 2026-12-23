import QtQuick

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

import "services"
import "dashboard"
import "bar"
import "ui"
import "panels"

ShellRoot {
    id: shell

    // Survives the hot reload matugen triggers by rewriting Colors.qml.
    PersistentProperties {
        id: state
        reloadableId: "dashboardState"

        property bool expanded: false
        // SUPER+A layout cheat sheet (ui/KeymapOverlay.qml).
        property bool keymap: false
    }

    // qs ipc call keymap toggle|shape -- SUPER+A / SUPER+SHIFT+A in hypr/hyprland.lua.
    IpcHandler {
        target: "keymap"

        function toggle(): void { state.keymap = !state.keymap }
        function shape(): void {
            keymap.flip();
            state.keymap = true;
        }
    }

    // qs ipc call dashboard toggle -- bound to SUPER+G in hypr/hyprland.lua.
    IpcHandler {
        target: "dashboard"

        function toggle(): void { state.expanded = !state.expanded }
        function expand(): void { state.expanded = true }
        function collapse(): void { state.expanded = false }
        function status(): string { return state.expanded ? "expanded" : "collapsed" }
    }

    property bool askOpen: false
    // Esc then steps back to the hub; Ask is its own window, so it can't ride menuStack.
    property bool askFromHub: false
    onAskOpenChanged: if (!askOpen) askFromHub = false

    function askBack(): void {
        const back = shell.askFromHub;
        shell.askOpen = false;
        if (!back) return;
        shell.menuStack = [];
        shell.menuForward = false;
        shell.menuStep = true;
        shell.activeMenu = "hub";
    }

    // qs ipc call ask toggle: always starts a new conversation.
    IpcHandler {
        target: "ask"

        function toggle(): void {
            shell.askOpen = !shell.askOpen;
            if (shell.askOpen) AskService.startNewConversation();
        }
        function close(): void { shell.askOpen = false; }
    }

    // "" | "calendar" | "network" | "bluetooth" | "audio" | "media" | "notifications" | "home"
    property string activePanel: ""
    // Lags activePanel, so a closing panel keeps its content while Reveal animates it out.
    property string shownPanel: ""
    // See Bar.originFromRight; every bar has the same layout, so the first one will do.
    property real panelOrigin: -1
    property Item primaryBar: null
    onActivePanelChanged: {
        if (activePanel === "")
            return;
        shownPanel = activePanel;
        panelOrigin = primaryBar ? primaryBar.originFromRight(activePanel) : -1;
    }

    function togglePanel(name: string): void {
        shell.activePanel = shell.activePanel === name ? "" : name;
    }

    // qs ipc call panel toggle <name>: no keybind, kept for scripts.
    IpcHandler {
        target: "panel"

        function toggle(name: string): void { shell.togglePanel(name); }
        function close(): void { shell.activePanel = ""; }
    }

    // qs ipc call audio cycleSink: no keybind, kept for scripts.
    IpcHandler {
        target: "audio"

        function cycleSink(): void { Audio.cycleSink(1); }
        function prevSink(): void { Audio.cycleSink(-1); }
        function toggleMute(): void { Audio.toggleMute(); }
        function sink(): string { return Audio.sinkName; }
    }

    // "" | "hub" | a hub page | "launcher" | "clipboard" | "wallpaper" | "power" | "monitor" | "keybinds"
    property string activeMenu: ""
    // Same latch as shownPanel, for the menu window.
    property string shownMenu: ""
    onActiveMenuChanged: if (activeMenu !== "") shownMenu = activeMenu

    // Pages under the current one, for Esc to step back through.
    property var menuStack: []
    // Set for one page swap, so menuWin plays the page transition instead of a fresh open.
    property bool menuStep: false
    property bool menuForward: true
    // The hub tile last opened, restored when a page backs out to the hub.
    property int hubIndex: 0
    // Restored when a page the search opened backs out to it.
    property string paletteQuery: ""
    property int paletteIndex: 0
    // Lines the search's input up with the hub's search pill; -1 until the hub has been shown.
    property real hubCardTop: -1

    function openMenu(name: string): void {
        shell.paletteQuery = "";
        shell.paletteIndex = 0;
        shell.menuStack = [];
        shell.menuStep = false;
        shell.activeMenu = name;
    }
    function closeMenu(): void {
        shell.menuStack = [];
        shell.activeMenu = "";
    }
    function menuPush(name: string): void {
        if (name === "launcher") {
            shell.paletteQuery = "";
            shell.paletteIndex = 0;
        }
        shell.menuStack = shell.menuStack.concat([shell.activeMenu]);
        shell.menuForward = true;
        shell.menuStep = true;
        shell.activeMenu = name;
    }
    function menuBack(): void {
        if (shell.menuStack.length === 0) {
            shell.closeMenu();
            return;
        }
        const prev = shell.menuStack[shell.menuStack.length - 1];
        shell.menuStack = shell.menuStack.slice(0, -1);
        shell.menuForward = false;
        shell.menuStep = true;
        shell.activeMenu = prev;
    }

    function hubSelect(key: string, index: int): void {
        shell.hubIndex = index;
        switch (key) {
        case "ask":
            shell.closeMenu();
            shell.askOpen = true;
            shell.askFromHub = true;
            AskService.startNewConversation();
            break;
        case "resize":
            shell.closeMenu();
            // A Lua expression: this Hyprland config evaluates dispatch arguments as Lua.
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap('resize')"]);
            break;
        case "reload":
            shell.closeMenu();
            Quickshell.execDetached(["hyprctl", "reload"]);
            break;
        case "dashboard":
            shell.closeMenu();
            state.expanded = true;
            break;
        default:
            shell.menuPush(key);
        }
    }

    // qs ipc call menu toggle <name>
    IpcHandler {
        target: "menu"

        function open(name: string): void { shell.openMenu(name); }
        // A hub page counts as the hub being open, so a second SUPER+T closes the menu from any depth.
        function toggle(name: string): void {
            const here = shell.activeMenu === name || (shell.activeMenu !== "" && shell.menuStack[0] === name);
            if (here)
                shell.closeMenu();
            else
                shell.openMenu(name);
        }
        // qs ipc call menu search "=2^10"
        function search(query: string): void {
            // Already showing: the Loader won't rebuild it, so set it live.
            if (shell.activeMenu === "launcher" && menuLoader.item) {
                menuLoader.item.setQuery(query);
                return;
            }
            shell.menuStack = [];
            shell.menuStep = false;
            shell.paletteQuery = query;
            shell.paletteIndex = 0;
            shell.activeMenu = "launcher";
        }
        function close(): void { shell.closeMenu(); }
    }

    // Singletons are created on first use; these own IpcHandlers or saved state, so load them at startup.
    readonly property var eagerServices: [NightLight, Brightness, Recorder, Caffeine, Media]

    // Only the dashboard shows machine stats; closed, the slow poll keeps its graphs warm.
    Binding {
        target: SysMon
        property: "fast"
        value: state.expanded
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWin
            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            margins {
                top: Theme.barMarginTop
                left: Theme.barMarginSide
                right: Theme.barMarginSide
            }

            implicitHeight: Theme.barHeight
            color: "transparent"
            // Bar height plus its top margin, so window gaps don't creep under it.
            exclusiveZone: Theme.barHeight + Theme.barMarginTop

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell-bar"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // An inhibitor has to hang off a mapped surface; one screen's bar is enough.
            IdleInhibitor {
                window: barWin
                enabled: Caffeine.enabled && shell.primaryBar === bar
            }

            // Another bar takes over caffeine and the panel origin; deferred so the dying bar is gone first.
            Connections {
                target: shell
                function onPrimaryBarChanged() {
                    if (!shell.primaryBar) Qt.callLater(() => { if (!shell.primaryBar && bar) shell.primaryBar = bar; });
                }
            }

            Bar {
                id: bar
                anchors.fill: parent
                Component.onCompleted: if (!shell.primaryBar) shell.primaryBar = bar
                Component.onDestruction: if (shell.primaryBar === bar) shell.primaryBar = null
                screen: barWin.screen
                onPanelRequested: name => shell.togglePanel(name)
            }
        }
    }

    PanelWindow {
        id: panelWin
        visible: panelReveal.live

        anchors {
            top: true
            right: true
        }

        // Offset by the shadow headroom, which ui/Panel.qml pads back.
        margins {
            top: Theme.barHeight + Theme.barMarginTop * 2 - Theme.inset
            right: 0
        }

        implicitWidth: Theme.panelW + Theme.inset + Theme.barMarginSide
        implicitHeight: Math.max(1, panelLoader.item ? panelLoader.item.implicitHeight : 1)
        color: "transparent"
        // Ignore the bar's exclusive zone, or the compositor counts the bar twice and the card sits too low.
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-panel"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        // Empty while closing, so clicks go to whatever is underneath.
        mask: Region { item: panelReveal.shown && panelLoader.item ? panelLoader.item.card : null }

        // Modal while open: a click anywhere else clears the grab, which closes the overlay.
        HyprlandFocusGrab {
            windows: [panelWin]
            active: shell.activePanel !== ""
            onCleared: shell.activePanel = ""
        }

        // Takes keyboard focus on open, so panels work without a click first.
        FocusScope {
            id: panelFocus
            anchors.fill: parent
            focus: shell.activePanel !== ""

            Keys.onEscapePressed: shell.activePanel = ""

            Reveal {
                id: panelReveal
                anchors.fill: parent
                shown: shell.activePanel !== ""
                style: "morph"

                Loader {
                    id: panelLoader
                    anchors.fill: parent
                    active: panelReveal.live

                    Binding {
                        target: panelLoader.item
                        property: "reveal"
                        value: panelReveal.progress
                        when: panelLoader.item !== null
                    }
                    Binding {
                        target: panelLoader.item
                        property: "originFromRight"
                        value: shell.panelOrigin
                        when: panelLoader.item !== null
                    }

                    sourceComponent: {
                        switch (shell.shownPanel) {
                        case "calendar": return calendarPanel;
                        case "network": return networkPanel;
                        case "wifiqr": return wifiSharePanel;
                        case "bluetooth": return bluetoothPanel;
                        case "audio": return audioPanelC;
                        case "media": return mediaPanelC;
                        case "notifications": return notificationsPanelC;
                        case "home": return homePanelC;
                        default: return null;
                        }
                    }
                }
            }
        }
    }

    Component {
        id: calendarPanel
        Panel { title: "Calendar"; Calendar {} }
    }
    Component {
        id: networkPanel
        Panel { title: "Network"; Network { onShareRequested: shell.activePanel = "wifiqr" } }
    }
    Component {
        id: wifiSharePanel
        Panel { title: "Share Wi-Fi"; WifiShare {} }
    }
    Component {
        id: bluetoothPanel
        Panel { title: "Bluetooth"; Bluetooth {} }
    }
    Component {
        id: audioPanelC
        Panel { title: "Audio"; AudioPanel {} }
    }
    Component {
        id: mediaPanelC
        Panel { title: "Now playing"; MediaPanel {} }
    }
    Component {
        id: homePanelC
        Panel { title: "Home"; HomePanel {} }
    }
    Component {
        id: notificationsPanelC
        Panel { title: "Notifications"; NotificationCenter {} }
    }

    // Overlay layer to show over fullscreen video; empty mask so it never takes a click or focus.
    PanelWindow {
        id: osdWin
        visible: osdReveal.live
        screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) ?? null

        anchors.bottom: true
        margins.bottom: Theme.osdBottom
        implicitWidth: Theme.osdW + Theme.inset * 2
        implicitHeight: Theme.osdH + Theme.inset * 2
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-osd"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}

        Reveal {
            id: osdReveal
            anchors.fill: parent
            shown: osd.shown

            Osd {
                id: osd
                anchors.fill: parent
            }
        }
    }

    // Overlay layer, empty mask, no focus: it stays up while you type through it.
    PanelWindow {
        visible: keymapReveal.live
        screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) ?? null

        anchors.bottom: true
        margins.bottom: Theme.inset
        implicitWidth: keymap.implicitWidth
        implicitHeight: keymap.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-keymap"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}

        Reveal {
            id: keymapReveal
            anchors.fill: parent
            shown: state.keymap

            KeymapOverlay {
                id: keymap
                anchors.fill: parent
                active: state.keymap
            }
        }
    }

    // One screen only, not one per monitor.
    PanelWindow {
        id: notifWin

        anchors {
            top: true
            right: true
        }

        margins {
            top: Theme.notifMargin
            right: Theme.notifMargin
        }

        implicitWidth: Theme.notifWidth
        implicitHeight: Math.max(1, stack.implicitHeight)
        color: "transparent"
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region { item: stack }

        NotificationStack {
            id: stack
            anchors.top: parent.top
            anchors.right: parent.right
        }
    }

    PanelWindow {
        id: dashboardWin
        visible: dashReveal.live

        implicitWidth: Theme.cardW + Theme.inset * 2
        implicitHeight: Theme.cardH + Theme.inset * 2

        color: "transparent"
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-dashboard"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        mask: Region { item: dashReveal.shown ? (dashLoader.item ?? null) : null }

        // Modal while open, same as panelWin's grab.
        HyprlandFocusGrab {
            windows: [dashboardWin]
            active: state.expanded
            onCleared: state.expanded = false
        }

        FocusScope {
            id: dashFocus
            anchors.fill: parent
            focus: state.expanded

            Keys.onEscapePressed: state.expanded = false

            Reveal {
                id: dashReveal
                anchors.fill: parent
                shown: state.expanded

                Loader {
                    id: dashLoader
                    anchors.fill: parent
                    active: dashReveal.live
                    sourceComponent: Card {}
                }
            }
        }
    }

    PanelWindow {
        id: askWin
        visible: askReveal.live

        implicitWidth: Theme.askW + Theme.inset * 2
        implicitHeight: Theme.askH + Theme.inset * 2

        color: "transparent"
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-ask"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        mask: Region { item: askReveal.shown ? (askLoader.item ?? null) : null }

        // Modal while open, same as panelWin's grab.
        HyprlandFocusGrab {
            windows: [askWin]
            active: shell.askOpen
            onCleared: shell.askOpen = false
        }

        FocusScope {
            id: askFocus
            anchors.fill: parent
            focus: shell.askOpen

            Keys.onEscapePressed: shell.askBack()

            Reveal {
                id: askReveal
                anchors.fill: parent
                shown: shell.askOpen

                Loader {
                    id: askLoader
                    anchors.fill: parent
                    active: askReveal.live
                    sourceComponent: Ask { onCloseRequested: shell.askOpen = false }
                }
            }
        }
    }

    // Fixed at the largest a menu can be: resizing a layer surface per keystroke makes it jump.
    PanelWindow {
        id: menuWin
        visible: menuReveal.live

        // Changes on open only, never while typing.
        readonly property bool tall: ["hub", "launcher", "wallpaper", "network", "bluetooth", "audio", "wifiqr", "media", "quick", "notifications", "monitor"].includes(shell.shownMenu)
        implicitWidth: (shell.shownMenu === "wallpaper" ? Theme.menuWideW : Theme.menuW) + Theme.inset * 2
        implicitHeight: (menuWin.tall ? Theme.menuWideH : Theme.menuMaxH) + Theme.inset * 2

        color: "transparent"
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        mask: Region { item: menuReveal.shown ? (menuLoader.item ?? null) : null }

        // Modal while open, same as panelWin's grab.
        HyprlandFocusGrab {
            windows: [menuWin]
            active: shell.activeMenu !== ""
            onCleared: shell.closeMenu()
        }

        FocusScope {
            id: menuFocus
            anchors.fill: parent
            focus: shell.activeMenu !== ""

            // Pages leave Esc unaccepted, so it lands here.
            Keys.onEscapePressed: shell.menuBack()

            Reveal {
                id: menuReveal
                anchors.fill: parent
                shown: shell.activeMenu !== ""

                Loader {
                    id: menuLoader
                    anchors.fill: parent
                    active: menuReveal.live

                    // Grows in going deeper, settles down from larger going back.
                    onLoaded: {
                        if (!shell.menuStep)
                            return;
                        shell.menuStep = false;
                        pageIn.restart();
                    }

                    ParallelAnimation {
                        id: pageIn

                        NumberAnimation {
                            target: menuLoader
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.durFade
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.easeOutQuint
                        }
                        NumberAnimation {
                            target: menuLoader
                            property: "scale"
                            from: shell.menuForward ? 0.94 : 1.04
                            to: 1
                            duration: Theme.durRow
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.easeOutQuint
                        }
                    }

                    sourceComponent: {
                        switch (shell.shownMenu) {
                        case "hub": return hubMenu;
                        case "network": return networkPage;
                        case "bluetooth": return bluetoothPage;
                        case "audio": return audioPage;
                        case "wifiqr": return wifiSharePage;
                        case "launcher": return launcherMenu;
                        case "clipboard": return clipboardMenu;
                        case "wallpaper": return wallpaperMenu;
                        case "power": return powerMenu;
                        case "monitor": return monitorMenu;
                        case "keybinds": return keybindsMenu;
                        case "media": return mediaPage;
                        case "quick": return quickPage;
                        case "notifications": return notificationsPage;
                        default: return null;
                        }
                    }
                }
            }
        }
    }

    Component {
        id: launcherMenu
        Launcher {
            topPin: shell.hubCardTop >= 0 ? shell.hubCardTop : Theme.inset * 4
            initialQuery: shell.paletteQuery
            initialIndex: shell.paletteIndex
            onQueryEdited: text => shell.paletteQuery = text
            onCurrentIndexChanged: shell.paletteIndex = currentIndex
            onOpenPage: key => shell.hubSelect(key, shell.hubIndex)
            onCloseRequested: shell.closeMenu()
        }
    }
    Component { id: clipboardMenu; Clipboard    { onCloseRequested: shell.closeMenu() } }
    Component { id: wallpaperMenu; Wallpaper    { onCloseRequested: shell.closeMenu() } }
    Component { id: powerMenu;     PowerMenu    { onCloseRequested: shell.closeMenu() } }
    Component { id: monitorMenu;   MonitorPlace { onCloseRequested: shell.closeMenu() } }
    Component { id: keybindsMenu;  Keybinds     { onCloseRequested: shell.closeMenu() } }

    // SUPER+T and the bar panels it hosts as its own pages (ui/Sheet.qml).
    Component {
        id: hubMenu
        Hub {
            // Assigned once, not bound: menuStep drops back to false after load and would snap the cursor home.
            Component.onCompleted: if (shell.menuStep) currentIndex = shell.hubIndex
            onCardTopChanged: if (cardTop > 0) shell.hubCardTop = cardTop
            onSelected: key => shell.hubSelect(key, currentIndex)
            onCloseRequested: shell.closeMenu()
        }
    }
    Component {
        id: networkPage
        Sheet {
            title: "Network"; glyph: "󰖩"; hue: Colors.purple
            onCloseRequested: shell.closeMenu()
            Network { onShareRequested: shell.menuPush("wifiqr") }
        }
    }
    Component {
        id: wifiSharePage
        Sheet {
            title: "Share Wi-Fi"; glyph: "󰐲"; hue: Colors.purple
            trail: ["Menu", "Network"]
            onCloseRequested: shell.closeMenu()
            WifiShare {}
        }
    }
    Component {
        id: bluetoothPage
        Sheet {
            title: "Bluetooth"; glyph: "󰂯"; hue: Colors.blue
            onCloseRequested: shell.closeMenu()
            Bluetooth {}
        }
    }
    Component {
        id: audioPage
        Sheet {
            title: "Audio"; glyph: "󰕾"; hue: Colors.orange
            onCloseRequested: shell.closeMenu()
            AudioPanel {}
        }
    }
    Component {
        id: mediaPage
        Sheet {
            title: "Now playing"; glyph: "󰝚"; hue: Theme.green
            onCloseRequested: shell.closeMenu()
            MediaPanel {}
        }
    }
    Component {
        id: quickPage
        Sheet {
            title: "Quick settings"; glyph: "󰒓"; hue: Theme.yellow
            onCloseRequested: shell.closeMenu()
            QuickSettings { onCloseRequested: shell.closeMenu() }
        }
    }
    Component {
        id: notificationsPage
        Sheet {
            title: "Notifications"; glyph: "󰂚"; hue: Colors.accent
            onCloseRequested: shell.closeMenu()
            NotificationCenter {}
        }
    }
}

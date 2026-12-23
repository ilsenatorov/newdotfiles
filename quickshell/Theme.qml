pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property string font: Local.values["FONT"] || "MesloLGS NF"

    readonly property real s: Local.uiScale

    readonly property int fsLabel: Math.round(14 * s)
    readonly property int fsValue: Math.round(15 * s)

    // Fixed size, so the layer surface never renegotiates geometry while open; inset is shadow headroom.
    readonly property int cardW: Math.round(1040 * s)
    // Without a homeserver the home row (184 + one 12px gap, unscaled) goes.
    readonly property bool dashHome: Local.homeserver !== ""
    readonly property int cardH: Math.round((dashHome ? 860 : 860 - 196) * s)

    readonly property int askW: Math.round(760 * s)
    readonly property int askH: Math.round(640 * s)
    readonly property int inset: Math.round(12 * s)

    readonly property int radius: 12
    readonly property int pad: Math.round(22 * s)

    // ---- bar ----------------------------------------------------------
    // hyprland.lua's gaps_out (8) matches the side margin; if UI_SCALE changes it, set gaps_out in local.lua.
    readonly property int barHeight: Math.round(40 * s)
    readonly property int barMarginTop: Math.round(6 * s)
    readonly property int barMarginSide: Math.round(8 * s)
    readonly property int barPillPadH: Math.round(10 * s)
    readonly property int barPillGap: Math.round(6 * s)
    readonly property int fsBar: Math.round(16 * s)

    readonly property color barPill: Qt.alpha(Colors.baseBg, 0.85)

    // ---- notifications --------------------------------------------------
    readonly property int notifWidth: Math.round(380 * s)
    readonly property int notifMinHeight: Math.round(76 * s)
    readonly property int notifMaxVisible: 5
    readonly property int notifMargin: Math.round(6 * s)
    readonly property int notifBorder: 2
    readonly property int notifIconSize: Math.round(48 * s)
    readonly property int notifDefaultTimeout: 6000
    readonly property int notifLowTimeout: 4000

    // ---- menus ------------------------------------------------------------
    readonly property int menuW: Math.round(560 * s)
    readonly property int menuNarrowW: Math.round(340 * s)
    readonly property int menuMaxH: Math.round(520 * s)
    readonly property int menuRowH: Math.round(38 * s)
    readonly property int menuIconSize: Math.round(26 * s)
    readonly property int menuMapH: Math.round(260 * s)
    // Workspace id -> its SUPER key; must match wsKeys in hypr/hyprland.lua.
    readonly property var wsKeys: ["B", "L", "D", "W", "Z", ";", "F", "O", "U", "J"]

    readonly property int menuWideW: Math.round(1200 * s)
    readonly property int menuWideH: Math.round(700 * s)  // fits the hub with two app rows
    readonly property int wallSlideW: Math.round(760 * s)
    readonly property int wallSlideH: Math.round(428 * s)
    // Less than a slide's width, so neighbours tuck behind the current one.
    readonly property int wallSlideStep: Math.round(460 * s)
    readonly property int wallSwatchH: Math.round(18 * s)

    // ---- panels -----------------------------------------------------------
    readonly property int panelW: Math.round(340 * s)

    // ---- media ------------------------------------------------------------
    readonly property int mediaArt: Math.round(96 * s)
    readonly property int mediaTitleMaxW: Math.round(240 * s)

    // ---- OSD --------------------------------------------------------------
    readonly property int osdW: Math.round(300 * s)
    readonly property int osdH: Math.round(52 * s)
    readonly property int osdBottom: Math.round(80 * s)
    readonly property int osdTimeout: 1200

    // ---- per-module bar colors, ported 1:1 from waybar/style.css ---------
    readonly property color green: Colors.baseGreen
    readonly property color orange: Colors.baseOrange
    readonly property color blueGray: Colors.baseDim

    // Keep above the layer rule's ignore_alpha (0.2 in hypr/hyprland.lua) or Hyprland stops blurring it.
    readonly property color surface: Qt.alpha(Colors.baseBg, 0.4)

    // Nearly solid: popups can open over bright windows, where `surface` reads poorly.
    readonly property color windowSurface: Qt.alpha(Colors.baseBg, 0.95)
    readonly property int windowBorderW: 1
    readonly property color windowBorder: rule
    readonly property color windowShadow: Colors.baseShadow
    readonly property color fg: Colors.baseFg
    // Lightened: the base dim is about 4.2:1 on a tile, under the 4.5:1 for small text.
    readonly property color dim: Qt.lighter(Colors.baseDim, 1.2)
    readonly property color rule: Colors.baseBorder
    readonly property color track: Qt.alpha(Colors.baseBorder, 0.35)
    readonly property color divider: Qt.alpha(Colors.baseBorder, 0.5)

    readonly property color red: Colors.baseRed
    readonly property color yellow: Colors.baseYellow

    // Yellow from `warn`, red from `crit`, else `base`.
    function level(v: real, warn: real, crit: real, base: color): color {
        return v >= crit ? red : (v >= warn ? yellow : base);
    }

    // hyprland.lua's easeOutQuint, in the 6-real form easing.bezierCurve wants.
    readonly property var easeOutQuint: [0.23, 1.0, 0.32, 1.0, 1.0, 1.0]

    readonly property int durFast: 140
    readonly property int durHover: 180
    readonly property int durFade: 220
    readonly property int durRow: 260
    readonly property int durBar: 450
    readonly property int durStagger: 25
    // ui/Panel.qml's droplet: long enough to read as liquid, not a flicker.
    readonly property int durMorphIn: 620
    readonly property int durMorphOut: 300
}

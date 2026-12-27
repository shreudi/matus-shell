pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Expressive interactive desk layout hero card with magnetic edge snapping and gap closing.
Rectangle {
    id: root

    property var tone: null
    property var monitors: []
    property int selectedIndex: 0
    property bool interactive: true
    property bool connectBottom: false

    property real _zoomMultiplier: 1.0

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property var _active: (root.monitors || []).filter(m => m.on && (!m.mirror || m.mirror === ""))
    readonly property var _parked: (root.monitors || []).filter(m => !m.on || (m.mirror && m.mirror !== ""))
    readonly property var _selected: (root.monitors && root.monitors.length > 0) ? root.monitors[Math.min(root.selectedIndex, root.monitors.length - 1)] : null
    readonly property bool _canDisableSelected: !!(root._selected && (!root._selected.on || root._active.length > 1 || (root._selected.mirror && root._selected.mirror !== "")))
    readonly property var _box: {
        if (root._active.length === 0)
            return {
                x: 0,
                y: 0,
                w: 1920,
                h: 1080
            }
        const rects = root._active.map(m => MatusMonitorService.area(m))
        const minX = Math.min(...rects.map(r => r.x))
        const minY = Math.min(...rects.map(r => r.y))
        return {
            x: minX,
            y: minY,
            w: Math.max(...rects.map(r => r.x + r.w)) - minX,
            h: Math.max(...rects.map(r => r.y + r.h)) - minY
        }
    }
    readonly property real _sideStripWidth: root._parked.length > 0 ? Math.round(148 * Theming.paddingMultiplier) : 0
    readonly property real _padH: Math.round(28 * Theming.paddingMultiplier)
    readonly property real _headerH: Math.round(68 * Theming.paddingMultiplier)
    readonly property real _roomW: Math.max(120, root.width - root._padH * 2 - root._sideStripWidth)
    readonly property real _maxMonitorW: Math.max(...(root._active.length > 0 ? root._active : [
            {
                w: 1920,
                h: 1080,
                scale: 1,
                transform: 0,
                x: 0,
                y: 0
            }
        ]).map(m => MatusMonitorService.area(m).w))
    readonly property real _fitScale: Math.min(root._roomW / Math.max(1, root._box.w), Math.round(220 * Theming.paddingMultiplier) / Math.max(1, root._box.h), Math.round(380 * Theming.paddingMultiplier) / Math.max(1, root._maxMonitorW))
    readonly property real _k: root._fitScale * 1.3 * root._zoomMultiplier
    readonly property real _left0: root._padH + (root._roomW - root._box.w * root._k) / 2
    readonly property real _top0: root._headerH + Math.round(18 * Theming.paddingMultiplier)
    readonly property string _wallpaperUrl: {
        const p = MatusWallpaperService.currentPath
        if (!p || p === "")
            return ""
        return p.startsWith("file://") ? p : "file://" + p
    }

    signal monitorSelected(int index)
    signal layoutChanged(var nextMonitors)
    signal toggleEnabledRequested(string name, bool enabled)

    // Reorders displays horizontally along a single row when dragged past a neighbour's centre.
    function _shuffleRow(name: string, x: real, y: real): var {
        const rects = root._active.map(m => Object.assign({
                name: m.name
            }, MatusMonitorService.area(m)))
        const me = rects.find(r => r.name === name)
        if (!me)
            return null
        const movingLeft = x < me.x
        const overlappingX = rects.some(p => rects.some(q => p !== q && p.x < q.x + q.w - 1 && q.x < p.x + p.w - 1))
        if (Math.abs(x - me.x) < 2 * Math.abs(y - me.y) || overlappingX)
            return null
        const edge = r => r === me ? (movingLeft ? x : x + me.w) : r.x + r.w / 2
        let cursor = Math.min(...rects.map(r => r.x))
        const nextX = {}
        const sorted = rects.slice().sort((p, q) => edge(p) - edge(q))
        for (let i = 0; i < sorted.length; i++) {
            nextX[sorted[i].name] = Math.round(cursor)
            cursor += sorted[i].w
        }
        return root.monitors.map(m => nextX[m.name] !== undefined ? Object.assign({}, m, {
                x: nextX[m.name]
            }) : m)
    }

    // Finds the closest non-overlapping edge with magnetic top/center/bottom and left/center/right alignment.
    function _snapLanding(name: string, x: real, y: real): var {
        const meMon = root._active.find(m => m.name === name)
        if (!meMon)
            return null
        const me = MatusMonitorService.area(meMon)
        const others = root._active.filter(m => m.name !== name).map(m => MatusMonitorService.area(m))
        if (others.length === 0)
            return null
        const snapDist = (60 / Math.max(0.01, root._k)) * 0.45
        const alignAxis = (v, anchors, lo, hi) => {
            for (let i = 0; i < anchors.length; i++) {
                if (Math.abs(v - anchors[i]) < snapDist)
                    return anchors[i]
            }
            return Math.max(lo, Math.min(hi, v))
        }
        let best = null
        for (let i = 0; i < others.length; i++) {
            const o = others[i]
            const ys = alignAxis(y, [o.y, o.y + (o.h - me.h) / 2, o.y + o.h - me.h], o.y - me.h + 100, o.y + o.h - 100)
            const xs = alignAxis(x, [o.x, o.x + (o.w - me.w) / 2, o.x + o.w - me.w], o.x - me.w + 100, o.x + o.w - 100)
            const candidates = [
                {
                    x: o.x - me.w,
                    y: ys
                },
                {
                    x: o.x + o.w,
                    y: ys
                },
                {
                    x: xs,
                    y: o.y - me.h
                },
                {
                    x: xs,
                    y: o.y + o.h
                }
            ]
            for (let j = 0; j < candidates.length; j++) {
                const p = candidates[j]
                const hit = others.some(q => p.x < q.x + q.w - 1 && p.x + me.w > q.x + 1 && p.y < q.y + q.h - 1 && p.y + me.h > q.y + 1)
                const dist = Math.hypot(p.x - x, p.y - y)
                if (!hit && (!best || dist < best.dist)) {
                    best = {
                        x: Math.round(p.x),
                        y: Math.round(p.y),
                        dist: dist
                    }
                }
            }
        }
        return best
    }

    implicitHeight: Math.max(Math.round(260 * Theming.paddingMultiplier), Math.round(root._top0 + root._box.h * root._k + 54 * Theming.paddingMultiplier))
    topLeftRadius: Math.round(28 * Theming.radiusMultiplier)
    topRightRadius: Math.round(28 * Theming.radiusMultiplier)
    bottomLeftRadius: root.connectBottom ? Theming.radiusSm : Math.round(28 * Theming.radiusMultiplier)
    bottomRightRadius: root.connectBottom ? Theming.radiusSm : Math.round(28 * Theming.radiusMultiplier)
    color: root.effTone.row
    clip: true

    // Clipped subtle watermark behind the desk layout
    ClippingRectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: "transparent"

        MaterialWatermark {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(-20 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(-16 * Theming.paddingMultiplier)
            color: Theming.withAlpha(root.effTone.acc, 0.055)
            scale: 1.45
        }
    }

    // Canvas header with status pill, title, zoom pill group, and power toggle
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Math.round(24 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(20 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(18 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(4 * Theming.spacingMultiplier)

            DeviceMetaPill {
                tone: root.effTone
                accentDot: true
                dotColor: root.interactive ? root.effTone.acc : root.effTone.onVariant
                text: root._active.length > 1 ? "Desk layout · Drag to arrange" : "Desk layout · " + (root.monitors.length === 1 ? "1 display" : root.monitors.length + " displays")
            }

            MatusText {
                text: root._selected ? (root._selected.title + " · " + root._selected.name) : "No displays detected"
                color: root.effTone.on
                size: Math.round(18 * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // Zoom control stepper
        MatusStepper {
            Layout.alignment: Qt.AlignVCenter
            tone: root.effTone
            value: Math.round(root._zoomMultiplier * 100)
            from: 60
            to: 160
            stepSize: 15
            suffix: "%"
            baseHeight: Math.round(32 * Theming.paddingMultiplier)
            onValueModified: newValue => root._zoomMultiplier = Math.round(newValue) / 100
        }

        // Enable / disable selected display toggle
        MatusButton {
            visible: root.monitors.length > 1 && root._selected !== null
            enabled: root.interactive && root._canDisableSelected
            iconName: (root._selected?.on ?? true) ? "visibility" : "visibility_off"
            text: (root._selected?.on ?? true) ? "On" : "Off"
            size: MatusButton.Size.XS
            tone: root.effTone
            active: root._selected?.on ?? false
            onClicked: {
                if (root._selected)
                    root.toggleEnabledRequested(root._selected.name, !root._selected.on)
            }
        }
    }

    // Parked strip divider
    Rectangle {
        visible: root._parked.length > 0
        x: root.width - root._sideStripWidth
        y: root._headerH + Math.round(10 * Theming.paddingMultiplier)
        width: 1
        height: parent.height - root._headerH - Math.round(24 * Theming.paddingMultiplier)
        color: Theming.withAlpha(root.effTone.on, 0.1)
    }

    // Parked strip label
    MatusText {
        visible: root._parked.length > 0
        x: root.width - root._sideStripWidth + Math.round(14 * Theming.paddingMultiplier)
        y: root._headerH + Math.round(8 * Theming.paddingMultiplier)
        text: "Parked"
        color: root.effTone.onVariant
        size: Math.round(11 * Theming.fontMultiplier)
        weight: MatusText.Weight.Medium
    }

    // Monitor rectangles
    Repeater {
        model: root.monitors ? root.monitors.length : 0

        Item {
            id: screen

            required property int index

            readonly property var m: root.monitors[index] ?? null
            readonly property var area: MatusMonitorService.area(screen.m)
            readonly property bool placed: !!(screen.m && screen.m.on && (!screen.m.mirror || screen.m.mirror === ""))
            readonly property bool chosen: root.selectedIndex === screen.index
            readonly property int parkedRow: root.monitors.slice(0, screen.index).filter(o => !o.on || (o.mirror && o.mirror !== "")).length

            property point _pull: Qt.point(0, 0)
            readonly property real _px: screen.placed ? (root._left0 + (screen.area.x - root._box.x) * root._k) : (root.width - root._sideStripWidth + Math.round(14 * Theming.paddingMultiplier))
            readonly property real _py: screen.placed ? (root._top0 + (screen.area.y - root._box.y) * root._k) : (root._headerH + Math.round(30 * Theming.paddingMultiplier) + screen.parkedRow * Math.round(78 * Theming.paddingMultiplier))

            x: screen._px + screen._pull.x
            y: screen._py + screen._pull.y
            z: drag.active ? 3 : screen.chosen ? 2 : 1
            width: Math.max(Math.round(80 * Theming.paddingMultiplier), screen.placed ? (screen.area.w * root._k - Math.round(4 * Theming.spacingMultiplier)) : (root._sideStripWidth - Math.round(28 * Theming.paddingMultiplier)))
            height: Math.max(Math.round(54 * Theming.paddingMultiplier), screen.placed ? (screen.area.h * root._k - Math.round(4 * Theming.spacingMultiplier)) : Math.round(66 * Theming.paddingMultiplier))
            scale: drag.active ? 1.03 : tap.pressed ? 0.98 : 1

            Behavior on x {
                enabled: !drag.active

                MatusAnim {
                    type: MatusAnim.Type.DefaultSpatial
                }
            }

            Behavior on y {
                enabled: !drag.active

                MatusAnim {
                    type: MatusAnim.Type.DefaultSpatial
                }
            }

            Behavior on width {
                MatusAnim {
                    type: MatusAnim.Type.FastSpatial
                }
            }

            Behavior on height {
                MatusAnim {
                    type: MatusAnim.Type.FastSpatial
                }
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.Type.FastSpatial
                }
            }

            // Outer bezel frame using accent tint when chosen
            Rectangle {
                anchors.fill: parent
                radius: Math.round(16 * Theming.radiusMultiplier)
                color: screen.chosen ? root.effTone.acc : root.effTone.well

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Inner rounded monitor viewport using single-FBO ClippingRectangle
            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: screen.chosen ? Math.round(3 * Theming.paddingMultiplier) : Math.round(2 * Theming.paddingMultiplier)
                radius: Math.round(13 * Theming.radiusMultiplier)
                color: root.effTone.well

                // Wallpaper preview for active monitors
                Image {
                    anchors.fill: parent
                    visible: root._wallpaperUrl !== "" && screen.placed
                    source: root._wallpaperUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize: Qt.size(Math.max(1, Math.round(parent.width * Screen.devicePixelRatio)), Math.max(1, Math.round(parent.height * Screen.devicePixelRatio)))
                    opacity: screen.chosen ? 0.78 : (hover.hovered ? 0.54 : 0.36)

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.Type.FastEffects
                        }
                    }
                }

                // Scrim for readable monitor labels
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: words.height + Math.round(18 * Theming.paddingMultiplier)
                    color: screen.chosen ? Theming.withAlpha(root.effTone.acc, 0.92) : Theming.withAlpha(root.effTone.well, 0.92)
                }

                // Monitor title and mode metadata
                Column {
                    id: words

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
                    anchors.rightMargin: Math.round(10 * Theming.paddingMultiplier)
                    anchors.bottomMargin: Math.round(8 * Theming.paddingMultiplier)
                    spacing: Math.round(1 * Theming.spacingMultiplier)

                    RowLayout {
                        width: parent.width
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusIcon {
                            visible: screen.chosen
                            text: "check_circle"
                            font.pixelSize: Math.round(13 * Theming.fontMultiplier)
                            color: root.effTone.accOn
                            fill: 1
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: screen.m ? screen.m.name : ""
                            color: screen.chosen ? root.effTone.accOn : root.effTone.on
                            size: Math.round(12 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    MatusText {
                        width: parent.width
                        text: {
                            if (!screen.m)
                                return ""
                            if (!screen.m.on)
                                return "Off"
                            if (screen.m.mirror && screen.m.mirror !== "")
                                return "Mirrors " + screen.m.mirror
                            return screen.m.w + " × " + screen.m.h + " · " + Math.round(screen.m.hz) + " Hz"
                        }
                        color: screen.chosen ? Theming.withAlpha(root.effTone.accOn, 0.88) : root.effTone.onVariant
                        size: Math.round(10 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        elide: Text.ElideRight
                    }
                }
            }

            // Active selection stand indicator
            Rectangle {
                visible: screen.placed
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: Math.round(6 * Theming.paddingMultiplier)
                width: screen.chosen ? Math.round(52 * Theming.paddingMultiplier) : Math.round(20 * Theming.paddingMultiplier)
                height: Math.round(4 * Theming.paddingMultiplier)
                radius: Math.round(2 * Theming.radiusMultiplier)
                color: screen.chosen ? root.effTone.acc : Theming.withAlpha(root.effTone.on, 0.2)

                Behavior on width {
                    MatusAnim {
                        type: MatusAnim.Type.FastSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            HoverHandler {
                id: hover

                cursorShape: drag.active ? Qt.ClosedHandCursor : (root.interactive && root._active.length > 1 && screen.placed ? Qt.OpenHandCursor : Qt.PointingHandCursor)
            }

            TapHandler {
                id: tap

                onPressedChanged: {
                    if (pressed)
                        root.monitorSelected(screen.index)
                }
            }

            DragHandler {
                id: drag

                target: null
                enabled: root.interactive && screen.placed && root._active.length > 1

                onTranslationChanged: {
                    if (active)
                        screen._pull = Qt.point(translation.x, translation.y)
                }

                onActiveChanged: {
                    if (active || !screen.m)
                        return
                    const targetX = screen.area.x + screen._pull.x / Math.max(0.01, root._k)
                    const targetY = screen.area.y + screen._pull.y / Math.max(0.01, root._k)
                    const shuffled = root._shuffleRow(screen.m.name, targetX, targetY)
                    if (shuffled) {
                        screen._pull = Qt.point(0, 0)
                        const changed = shuffled.some((m, i) => m.x !== root.monitors[i].x)
                        if (changed)
                            root.layoutChanged(MatusMonitorService.normalizeOrigin(shuffled))
                        return
                    }
                    const snapped = root._snapLanding(screen.m.name, targetX, targetY)
                    screen._pull = Qt.point(0, 0)
                    if (snapped && (snapped.x !== screen.area.x || snapped.y !== screen.area.y)) {
                        const updated = root.monitors.map(m => m.name === screen.m.name ? Object.assign({}, m, {
                                x: snapped.x,
                                y: snapped.y
                            }) : m)
                        root.layoutChanged(MatusMonitorService.normalizeOrigin(MatusMonitorService.closeGaps(updated)))
                    }
                }
            }
        }
    }
}

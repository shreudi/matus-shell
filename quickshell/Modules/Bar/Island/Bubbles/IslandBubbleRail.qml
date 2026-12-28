pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.UnifiedShell

// Dedicated BlobField rail hosting the left and right Dynamic Island bubble strips.
// Never joins bubbles to each other or to the island notch; bypasses ShellBackgrounds' 12-shape cap.
Item {
    id: root

    property var bar: null
    property var island: null

    readonly property bool bubblesEnabled: MatusConfig.bar.island.bubblesEnabled
    readonly property var leftIds: root._normalizedIds(MatusConfig.bar.island.leftBubbles)
    readonly property var rightIds: root._normalizedIds(MatusConfig.bar.island.rightBubbles)
    readonly property bool hasAnyBubbles: root.bubblesEnabled && (root.leftIds.length > 0 || root.rightIds.length > 0)

    readonly property int barOrientation: root.bar && root.bar.geometry ? root.bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int barEdge: root.bar && root.bar.geometry ? root.bar.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    readonly property bool islandAtTop: root.barOrientation === BarGeometry.Orientation.Vertical || root.barEdge === BarGeometry.Edge.Start

    readonly property real diameter: Math.round(32 * Theming.paddingMultiplier)
    readonly property real _compactHeight: root.island ? root.island.compactHeight : Theming.islandHeight
    readonly property real _frameClearance: (root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandNotch) ? root.bar.geometry.frameInset : 0
    readonly property real _floatInset: (root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandNotch) ? Math.max(root._frameClearance + Math.round(4 * Theming.paddingMultiplier), Math.round((root._compactHeight - root.diameter) / 2)) : Math.round((root._compactHeight - root.diameter) / 2)
    // Tuck circles into the concave notch curve rather than pushing past the full corner radius.
    readonly property real flareClearance: (root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandNotch) ? Math.round(MatusConfig.bar.island.roundCornerSize * 0.1) : 0
    readonly property real edgeGap: Math.round(3 * Theming.spacingMultiplier)
    readonly property real bubbleGap: Math.round(6 * Theming.spacingMultiplier)
    readonly property real restY: root.islandAtTop ? root._floatInset : (root.height - root._floatInset - root.diameter)

    // Reactive nudge & recoil driven by island hover, expand, and width morphs.
    readonly property real _targetNudgeX: {
        if (!root.island)
            return 0
        if (root.island.isExpanded)
            return Math.round(5 * Theming.spacingMultiplier)
        if (root.island.isHovered)
            return Math.round(3 * Theming.spacingMultiplier)
        return 0
    }
    readonly property real _targetNudgeY: {
        if (!root.island || !root.island.isExpanded)
            return 0
        const shift = Math.round(2 * Theming.paddingMultiplier)
        return root.islandAtTop ? shift : -shift
    }
    property real _actionNudgeX: root._targetNudgeX
    property real _actionNudgeY: root._targetNudgeY
    readonly property real _recoilOffsetX: Math.round(islandRecoil.stretch * 14 * Theming.spacingMultiplier)
    readonly property real effectiveClearance: Math.max(0, root.flareClearance + root.edgeGap + root._actionNudgeX + root._recoilOffsetX)
    readonly property real effectiveY: root.restY + root._actionNudgeY

    readonly property int shadowMargin: Theming.shellShadowBlurMax
    readonly property int _fieldPad: root.shadowMargin + 12

    readonly property real leftStripWidth: root.bubblesEnabled && root.leftIds.length > 0 ? leftStrip.width : 0
    readonly property real rightStripWidth: root.bubblesEnabled && root.rightIds.length > 0 ? rightStrip.width : 0
    readonly property real _leftSpan: root.leftStripWidth > 0 ? (root.effectiveClearance + root.leftStripWidth) : 0
    readonly property real _rightSpan: root.rightStripWidth > 0 ? (root.effectiveClearance + root.rightStripWidth) : 0

    property real _sceneX: 0
    property real _sceneY: 0

    function _normalizedIds(raw): var {
        if (!raw || !Array.isArray(raw))
            return []
        const valid = []
        for (let i = 0; i < raw.length; i++) {
            const id = String(raw[i] ?? "")
            if (id === "media" || id === "clocktools" || id === "controlcenter" || id === "notifications" || id === "weather")
                valid.push(id)
        }
        return valid
    }

    function _componentFor(id: string): Component {
        switch (id) {
        case "media":
            return mediaComp
        case "clocktools":
            return clockToolsComp
        case "controlcenter":
            return controlCenterComp
        case "notifications":
            return notificationsComp
        case "weather":
            return weatherComp
        default:
            return null
        }
    }

    function _syncSceneOrigin(): void {
        if (!Theming.liquidGlassActive || !root.visible || !root.hasAnyBubbles)
            return
        const content = root.Window.window ? root.Window.window.contentItem : null
        if (!content)
            return
        const p = bubbleField.mapToItem(content, 0, 0)
        if (Math.abs(p.x - root._sceneX) > 0.5)
            root._sceneX = p.x
        if (Math.abs(p.y - root._sceneY) > 0.5)
            root._sceneY = p.y
    }

    function _collectShapes(): var {
        const shapes = []
        const fieldLeft = -root._leftSpan - root._fieldPad
        const baseY = root._fieldPad

        if (root.leftStripWidth > 0) {
            const stripX = leftStrip.x
            for (let i = 0; i < leftRepeater.count; i++) {
                const loader = leftRepeater.itemAt(i)
                const item = loader ? loader.item : null
                if (!item || item.width <= 0)
                    continue
                // Reading item.width & morphStretch keeps shapes reactive during expansion and jelly morphs.
                const _w = item.width
                const _s = item.morphStretch
                const _hs = item.hoverScale
                const _hy = item.hoverNudgeY
                const ox = stripX + loader.x - fieldLeft
                shapes.push(item.shapeFor(ox, baseY))
            }
        }

        if (root.rightStripWidth > 0) {
            const stripX = rightStrip.x
            for (let i = 0; i < rightRepeater.count; i++) {
                const loader = rightRepeater.itemAt(i)
                const item = loader ? loader.item : null
                if (!item || item.width <= 0)
                    continue
                const _w = item.width
                const _s = item.morphStretch
                const _hs = item.hoverScale
                const _hy = item.hoverNudgeY
                const ox = stripX + loader.x - fieldLeft
                shapes.push(item.shapeFor(ox, baseY))
            }
        }

        return shapes
    }

    anchors.fill: parent
    visible: root.hasAnyBubbles

    onVisibleChanged: {
        if (root.visible)
            root._syncSceneOrigin()
    }

    Component.onCompleted: root._syncSceneOrigin()

    Connections {
        function onAfterAnimating() {
            root._syncSceneOrigin()
        }

        target: root.Window.window
        enabled: Theming.liquidGlassActive && root.visible && root.hasAnyBubbles
    }

    Behavior on _actionNudgeX {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on _actionNudgeY {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Velocity spring reacting to island width morphs (expand, collapse, OSD/workspace glances).
    MatusJelly {
        id: islandRecoil

        source: root.width
        gain: 0.015
        openGain: 0.012
        maxStretch: 0.35
    }

    // Dedicated SDF field covering both bubble strips (zero fusing between bubbles or island).
    Item {
        id: fieldHost

        x: -root._leftSpan - root._fieldPad
        y: root.effectiveY - root._fieldPad
        width: root._leftSpan + root.width + root._rightSpan + 2 * root._fieldPad
        height: root.diameter + 2 * root._fieldPad
        z: 0

        BlobField {
            id: bubbleField

            anchors.fill: parent
            tint: Theming.surface
            floatTint: Theming.surface
            opacity: (!Theming.liquidGlassActive && MatusConfig.bar.island.transparent) ? Theming.shellSurfaceOpacity : 1.0
            layer.enabled: root.visible && !Theming.liquidGlassActive && MatusConfig.bar.island.transparent && Theming.shellSurfaceOpacity < 0.999
            shadowEnabled: MatusConfig.appearance.shadowsEnabled
            shadowRadius: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
            borderWidth: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
            borderColor: Theming.shellBorderBaseColor
            borderOpacity: Theming.liquidGlassActive ? 0 : (MatusConfig.bar.island.transparent ? Theming.shellBorderLayerOpacity : Theming.shellBorderOpacity)
            liquidGlass: Theming.liquidGlassActive
            sceneOrigin: Qt.point(root._sceneX, root._sceneY)
            smoothing: 0
            shapes: root._collectShapes()
        }
    }

    // Left bubble strip: index 0 sits closest to the island; expands leftward away from it.
    Row {
        id: leftStrip

        x: -root.effectiveClearance - width
        y: root.effectiveY
        spacing: root.bubbleGap
        layoutDirection: Qt.RightToLeft
        z: 1

        Repeater {
            id: leftRepeater

            model: root.bubblesEnabled ? root.leftIds : []

            delegate: Loader {
                required property string modelData
                required property int index

                width: item ? item.width : 0
                height: root.diameter
                sourceComponent: root._componentFor(modelData)

                onLoaded: {
                    if (item) {
                        item.island = root.island
                        item.isLeft = true
                        item.islandAtTop = Qt.binding(() => root.islandAtTop)
                        item.diameter = Qt.binding(() => root.diameter)
                        item.bubbleId = "left-" + index + "-" + modelData
                        item.bubbleKey = modelData
                    }
                }
            }
        }
    }

    // Right bubble strip: index 0 sits closest to the island; expands rightward away from it.
    Row {
        id: rightStrip

        x: root.width + root.effectiveClearance
        y: root.effectiveY
        spacing: root.bubbleGap
        z: 1

        Repeater {
            id: rightRepeater

            model: root.bubblesEnabled ? root.rightIds : []

            delegate: Loader {
                required property string modelData
                required property int index

                width: item ? item.width : 0
                height: root.diameter
                sourceComponent: root._componentFor(modelData)

                onLoaded: {
                    if (item) {
                        item.island = root.island
                        item.isLeft = false
                        item.islandAtTop = Qt.binding(() => root.islandAtTop)
                        item.diameter = Qt.binding(() => root.diameter)
                        item.bubbleId = "right-" + index + "-" + modelData
                        item.bubbleKey = modelData
                    }
                }
            }
        }
    }

    Component {
        id: mediaComp

        MediaBubble {}
    }

    Component {
        id: clockToolsComp

        ClockToolsBubble {}
    }

    Component {
        id: controlCenterComp

        ControlCenterBubble {}
    }

    Component {
        id: notificationsComp

        NotificationsBubble {}
    }

    Component {
        id: weatherComp

        WeatherBubble {}
    }
}

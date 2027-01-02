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
    readonly property real _floatInset: (root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandNotch) ? Math.max(root._frameClearance + Math.round(8 * Theming.paddingMultiplier), Math.round((root._compactHeight - root.diameter) / 2)) : Math.round((root._compactHeight - root.diameter) / 2)
    // Clear the concave notch flare in connected mode so bubbles never merge with the frame or island silhouette.
    readonly property real flareClearance: (root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandNotch) ? Math.round(MatusConfig.bar.island.roundCornerSize * 0.1) : 0
    readonly property real edgeGap: Math.round(1 * Theming.spacingMultiplier)
    readonly property real bubbleGap: Math.round(10 * Theming.spacingMultiplier)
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
        // Pill mode nudges DynamicIsland itself (and the rail moves with it), so only offset in notch mode.
        if (!root.island || !root.island.isExpanded || (root.bar && root.bar.geometry && !root.bar.geometry.isDynamicIslandNotch))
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
    readonly property int _fieldPad: root.shadowMargin + Math.round(12 * Theming.paddingMultiplier)

    readonly property real leftStripWidth: root.bubblesEnabled && root.leftIds.length > 0 ? leftStrip.width : 0
    readonly property real rightStripWidth: root.bubblesEnabled && root.rightIds.length > 0 ? rightStrip.width : 0
    readonly property real _leftSpan: root.leftStripWidth > 0 ? (root.effectiveClearance + root.leftStripWidth) : 0
    readonly property real _rightSpan: root.rightStripWidth > 0 ? (root.effectiveClearance + root.rightStripWidth) : 0

    property real _sceneX: 0
    property real _sceneY: 0

    function _normalizedIds(raw): var {
        // JsonAdapter arrays can arrive as QML/V4 sequences where Array.isArray() is false.
        if (!raw || raw.length === undefined || typeof raw === "string")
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

    function _appendRepeaterShapes(repeater: Repeater, stripX: real, fieldLeft: real, baseY: real, shapes: var): void {
        for (let i = 0; i < repeater.count; i++) {
            const slot = repeater.itemAt(i)
            const item = slot ? slot.bubble : null
            if (!item || item.width <= 0)
                continue
            // Reading geometry properties keeps shapes reactive during expansion and jelly morphs.
            const _w = item.width
            const _s = item.morphStretch
            const _hs = item.hoverScale
            const _hy = item.hoverNudgeY
            const _bx = slot.bubbleX
            shapes.push(item.shapeFor(stripX + slot.x + _bx - fieldLeft, baseY))
        }
    }

    function _collectShapes(): var {
        const shapes = []
        const fieldLeft = -root._leftSpan - root._fieldPad
        const baseY = root._fieldPad

        if (root.leftStripWidth > 0)
            root._appendRepeaterShapes(leftRepeater, leftStrip.x, fieldLeft, baseY, shapes)
        if (root.rightStripWidth > 0)
            root._appendRepeaterShapes(rightRepeater, rightStrip.x, fieldLeft, baseY, shapes)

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

        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    Behavior on _actionNudgeY {
        enabled: MatusOverlays.shellReady

        MatusAnim {
            type: MatusAnim.DefaultSpatial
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
            floatAlpha: (!Theming.liquidGlassActive && MatusConfig.bar.island.transparent) ? Theming.shellSurfaceOpacity : 1.0
            // Reduce bubble shadow opacity and blur slightly so clustered bubbles stay subtle.
            shadowEnabled: MatusConfig.appearance.shadows.enabled
            shadowRadius: Math.round(Theming.shellShadowBlurMax * 0.6)
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity * 0.7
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

            delegate: Item {
                id: leftSlot

                required property string modelData
                required property int index

                readonly property var bubble: leftLoader.item
                readonly property real _rawW: bubble ? bubble.width : 0
                readonly property real _scaleExtent: bubble ? Math.max(1, bubble.hoverScale) : 1
                readonly property real _jellyExtent: bubble ? Math.max(1, bubble.morphStretch) : 1
                readonly property real _hoverPadX: (_rawW * _jellyExtent * (_scaleExtent - 1)) / 2
                readonly property real bubbleX: width - _rawW - _hoverPadX

                width: _rawW * _jellyExtent * _scaleExtent
                height: root.diameter

                Loader {
                    id: leftLoader

                    x: leftSlot.bubbleX
                    y: 0
                    sourceComponent: root._componentFor(leftSlot.modelData)

                    onLoaded: {
                        if (item) {
                            item.island = root.island
                            item.isLeft = true
                            item.islandAtTop = Qt.binding(() => root.islandAtTop)
                            item.diameter = Qt.binding(() => root.diameter)
                            item.bubbleId = "left-" + leftSlot.index + "-" + leftSlot.modelData
                            item.bubbleKey = leftSlot.modelData
                        }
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

            delegate: Item {
                id: rightSlot

                required property string modelData
                required property int index

                readonly property var bubble: rightLoader.item
                readonly property real _rawW: bubble ? bubble.width : 0
                readonly property real _scaleExtent: bubble ? Math.max(1, bubble.hoverScale) : 1
                readonly property real _jellyExtent: bubble ? Math.max(1, bubble.morphStretch) : 1
                readonly property real _hoverPadX: (_rawW * _jellyExtent * (_scaleExtent - 1)) / 2
                readonly property real bubbleX: _hoverPadX

                width: _rawW * _jellyExtent * _scaleExtent
                height: root.diameter

                Loader {
                    id: rightLoader

                    x: rightSlot.bubbleX
                    y: 0
                    sourceComponent: root._componentFor(rightSlot.modelData)

                    onLoaded: {
                        if (item) {
                            item.island = root.island
                            item.isLeft = false
                            item.islandAtTop = Qt.binding(() => root.islandAtTop)
                            item.diameter = Qt.binding(() => root.diameter)
                            item.bubbleId = "right-" + rightSlot.index + "-" + rightSlot.modelData
                            item.bubbleKey = rightSlot.modelData
                        }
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

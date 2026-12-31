pragma ComponentBehavior: Bound

import "WidgetSnapping.js" as WidgetSnapping
import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Background AbstractWidget-style draggable wrapper with uniform scaling and layout mode cycling
Item {
    id: root

    default property alias content: contentSlot.data

    property bool locked: root.canvas ? root.canvas.locked : true
    property real initialX: 100
    property real initialY: 100
    property bool resizable: true
    property string resizeMode: "diagonal"
    property string settingsRoute: ""
    // MatusWidgetRegistry id — drives edit-mode selection, menu and drawer drops
    property string registryId: ""
    // Pre-gesture state for edit-mode undo entries (read by BackgroundWidgetEntry)
    property real dragStartX: 0
    property real dragStartY: 0
    property real widgetScale: 1.0
    property var availableModes: []
    property string currentMode: ""
    property var canvas: null

    readonly property bool dragging: root._dragging
    // Edit mode ignores the canvas lock: widgets are always editable there
    readonly property bool _dragLocked: root.locked && !MatusEditMode.active
    readonly property real effectiveScale: root.isResizing ? root.livePreviewScale : root.widgetScale
    readonly property real visualMarginX: width * (root.scale - 1.0) / 2.0
    readonly property real visualMarginY: height * (root.scale - 1.0) / 2.0
    readonly property real _editRevealT: (MatusEditMode.presented && root.canvas && root.canvas.width > 0) ? MatusEditMode.revealAt(root.x + root.width / 2, root.canvas.width) : 0.0
    readonly property bool _editKnobsIn: root._editRevealT > 0.55
    // Edit mode: always selectable. Unlocked canvas: selectable only while unlocked
    readonly property bool _isSelected: root.registryId !== "" && MatusEditMode.selectedWidget === root.registryId && (MatusEditMode.active || !root._dragLocked)

    property bool pulsing: false
    property bool lockPulseArmed: false
    property real pulseScale: root.pulsing ? 1.04 : 1.0
    property bool isResizing: false
    property real livePreviewScale: root.widgetScale
    property real resizeStartDist: 1.0
    property real resizeStartScale: 1.0
    property point resizeCenter: Qt.point(0, 0)
    property bool _nudging: false
    property bool _dragging: false
    property bool _dragPressed: false
    property bool _dragMoved: false
    property point _dragOriginCanvas: Qt.point(0, 0)
    property real _dragStartVisualX: 0
    property real _dragStartVisualY: 0
    property var _dragOtherRects: null

    signal positionCommitted(real newX, real newY)
    signal scaleCommitted(real newScale)
    signal resizeCommitted(real newScale, real newX, real newY, bool posChanged)
    signal modeChanged(string newMode)
    signal modeCycleRequested

    function visualRect() {
        return {
            x: root.x - root.visualMarginX,
            y: root.y - root.visualMarginY,
            width: root.width * root.scale,
            height: root.height * root.scale
        }
    }

    function _endDrag(cancelled) {
        root._dragPressed = false
        root._dragOtherRects = null
        if (root.canvas && root.canvas.clearSnapGuides)
            root.canvas.clearSnapGuides()
        if (root._dragging)
            root._dragging = false
        if (cancelled)
            root._dragMoved = false
    }

    // Widget box in scene coords (transform-aware) for menu/panel anchoring
    function _sceneRect() {
        var tl = root.mapToItem(null, 0, 0)
        var br = root.mapToItem(null, root.width, root.height)
        return {
            x: tl.x,
            y: tl.y,
            width: br.x - tl.x,
            height: br.y - tl.y
        }
    }

    function findCanvas(item) {
        var p = item
        while (p) {
            if (p.isWidgetCanvas === true)
                return p
            p = p.parent
        }
        return null
    }

    function clampX(value) {
        if (!root.canvas)
            return value
        var minX = root.visualMarginX
        var maxX = root.canvas.width - root.width - root.visualMarginX
        if (maxX < minX)
            return minX
        return Math.max(minX, Math.min(maxX, Math.round(value)))
    }

    function clampY(value) {
        if (!root.canvas)
            return value
        var minY = root.visualMarginY
        var maxY = root.canvas.height - root.height - root.visualMarginY
        if (maxY < minY)
            return minY
        return Math.max(minY, Math.min(maxY, Math.round(value)))
    }

    function applyConfigPosition() {
        root.x = root.clampX(root.initialX)
        root.y = root.clampY(root.initialY)
    }

    function updateCenterHighlight() {
        if (!root.canvas)
            return
        var centerX = root.x + root.width / 2
        var centerY = root.y + root.height / 2
        var canvasCenterX = root.canvas.width / 2
        var canvasCenterY = root.canvas.height / 2

        var nearX = Math.abs(centerX - canvasCenterX) <= 12 || Math.abs(root.x - canvasCenterX) <= 8 || Math.abs(root.x + root.width - canvasCenterX) <= 8
        var nearY = Math.abs(centerY - canvasCenterY) <= 12 || Math.abs(root.y - canvasCenterY) <= 8 || Math.abs(root.y + root.height - canvasCenterY) <= 8
        root.canvas.setCenterActive(nearX, nearY)
    }

    function quantizeScale(raw, freeStep) {
        var clamped = Math.max(0.50, Math.min(2.00, raw))
        if (freeStep)
            return Math.round(clamped * 100) / 100
        if (Math.abs(clamped - 1.0) <= 0.03)
            return 1.0
        return Math.max(0.50, Math.min(2.00, Math.round(clamped / 0.05) * 0.05))
    }

    // Arrow-key nudge: live move per press, committed as one burst (see finishNudge)
    function nudgeBy(dx, dy) {
        if (root._dragLocked || root.dragging || root.isResizing)
            return false
        if (!root._nudging) {
            root._nudging = true
            root.dragStartX = root.x
            root.dragStartY = root.y
            if (root.canvas)
                root.canvas.setNudging(true)
        }
        root.x = root.clampX(root.x + dx)
        root.y = root.clampY(root.y + dy)
        root.updateCenterHighlight()
        nudgeCommitTimer.restart()
        return true
    }

    function nudgeForKey(key, coarse) {
        var step = coarse ? 10 : 1
        if (key === Qt.Key_Left)
            return root.nudgeBy(-step, 0)
        if (key === Qt.Key_Right)
            return root.nudgeBy(step, 0)
        if (key === Qt.Key_Up)
            return root.nudgeBy(0, -step)
        if (key === Qt.Key_Down)
            return root.nudgeBy(0, step)
        return false
    }

    function finishNudge() {
        if (!root._nudging)
            return
        root._nudging = false
        nudgeCommitTimer.stop()
        if (root.canvas) {
            root.canvas.setCenterActive(false, false)
            root.canvas.setNudging(false)
        }
        if (root.x !== root.dragStartX || root.y !== root.dragStartY) {
            MatusSoundService.playUi("widget-snap")
            root.positionCommitted(root.x, root.y)
        }
    }

    function beginResize(mouse) {
        root.finishNudge()
        var center = root.mapToItem(null, root.width / 2, root.height / 2)
        var cursor = (mouse.scenePosition !== undefined) ? mouse.scenePosition : (mouse.globalPosition !== undefined ? mouse.globalPosition : resizeHandle.mapToItem(null, mouse.x, mouse.y))
        root.resizeCenter = Qt.point(center.x, center.y)
        root.resizeStartDist = Math.max(1, Math.hypot(cursor.x - center.x, cursor.y - center.y))
        root.resizeStartScale = root.widgetScale
        root.dragStartX = root.x
        root.dragStartY = root.y
        root.isResizing = true
        root.livePreviewScale = root.resizeStartScale
    }

    function updateResize(mouse) {
        if (!root.isResizing)
            return
        var cursor = (mouse.scenePosition !== undefined) ? mouse.scenePosition : (mouse.globalPosition !== undefined ? mouse.globalPosition : resizeHandle.mapToItem(null, mouse.x, mouse.y))
        var dist = Math.max(1, Math.hypot(cursor.x - root.resizeCenter.x, cursor.y - root.resizeCenter.y))
        var rawScale = root.resizeStartScale * (dist / root.resizeStartDist)
        var freeStep = Boolean(mouse.modifiers & Qt.ShiftModifier)
        root.livePreviewScale = root.quantizeScale(rawScale, freeStep)
    }

    function finishResize() {
        if (!root.isResizing)
            return
        var nextScale = root.livePreviewScale
        var nextX = root.clampX(root.initialX)
        var nextY = root.clampY(root.initialY)
        var scaleChanged = nextScale !== root.resizeStartScale
        var posChanged = nextX !== root.dragStartX || nextY !== root.dragStartY
        root.x = nextX
        root.y = nextY
        if (scaleChanged || posChanged) {
            root.resizeCommitted(nextScale, nextX, nextY, posChanged)
            root.scaleCommitted(nextScale)
        }
        root.isResizing = false
    }

    function resetScale() {
        var prevScale = root.widgetScale
        var prevX = root.x
        var prevY = root.y
        root.resizeStartScale = prevScale
        root.dragStartX = prevX
        root.dragStartY = prevY
        root.livePreviewScale = 1.0
        root.isResizing = true
        var nextX = root.clampX(root.initialX)
        var nextY = root.clampY(root.initialY)
        var scaleChanged = prevScale !== 1.0
        var posChanged = nextX !== prevX || nextY !== prevY
        root.x = nextX
        root.y = nextY
        if (scaleChanged || posChanged) {
            root.resizeCommitted(1.0, nextX, nextY, posChanged)
            root.scaleCommitted(1.0)
        }
        root.isResizing = false
    }

    function cycleMode() {
        if (root.availableModes.length <= 1)
            return
        var idx = root.availableModes.indexOf(root.currentMode)
        var nextIdx = (idx + 1) % root.availableModes.length
        var nextMode = root.availableModes[nextIdx]
        root.modeChanged(nextMode)
        root.modeCycleRequested()
    }

    implicitWidth: contentSlot.children.length > 0 ? contentSlot.children[0].implicitWidth : 0
    implicitHeight: contentSlot.children.length > 0 ? contentSlot.children[0].implicitHeight : 0
    width: implicitWidth
    height: implicitHeight
    scale: root.effectiveScale * root.pulseScale

    // shortcut: selection by registryId is ambiguous for shared-id cards (free
    // resources); the last wrapper to claim selection wins the nudge target
    on_IsSelectedChanged: {
        if (root._isSelected)
            MatusEditMode.selectedItem = root
        else if (MatusEditMode.selectedItem === root)
            MatusEditMode.selectedItem = null
    }

    Component.onDestruction: {
        root.finishNudge()
        if (root._dragging || root._dragPressed)
            root._endDrag(true)
        if (root.canvas && root.canvas.unregisterWrapper)
            root.canvas.unregisterWrapper(root)
        if (MatusEditMode.selectedItem === root)
            MatusEditMode.selectedItem = null
    }

    Component.onCompleted: {
        root.canvas = root.findCanvas(root)
        if (root.canvas && root.canvas.registerWrapper)
            root.canvas.registerWrapper(root)
        root.applyConfigPosition()
        root.lockPulseArmed = true
    }

    onInitialXChanged: if (root.canvas && !root.dragging && !root.isResizing)
        root.applyConfigPosition()

    onInitialYChanged: if (root.canvas && !root.dragging && !root.isResizing)
        root.applyConfigPosition()

    onXChanged: if (root.dragging)
        root.updateCenterHighlight()
    onYChanged: if (root.dragging)
        root.updateCenterHighlight()

    onImplicitWidthChanged: if (root.canvas && !root.dragging && !root.isResizing)
        root.applyConfigPosition()

    onImplicitHeightChanged: if (root.canvas && !root.dragging && !root.isResizing)
        root.applyConfigPosition()

    onLockedChanged: {
        if (root.locked && MatusEditMode.selectedItem === root)
            MatusEditMode.clearSelection()
        if (!root.lockPulseArmed || MatusEditMode.presented)
            return
        root.pulsing = true
        pulseTimer.restart()
    }

    onDraggingChanged: {
        if (root.canvas)
            root.canvas.setDragging(root.dragging)
        if (root.dragging) {
            root.finishNudge()
            root.dragStartX = root.x
            root.dragStartY = root.y
            root.updateCenterHighlight()
            return
        }
        root.x = root.clampX(root.x)
        root.y = root.clampY(root.y)
        if (root.canvas) {
            root.canvas.setCenterActive(false, false)
            if (root.canvas.clearSnapGuides)
                root.canvas.clearSnapGuides()
        }
        if (root.x !== root.dragStartX || root.y !== root.dragStartY) {
            MatusSoundService.playUi("widget-snap")
            root.positionCommitted(root.x, root.y)
        }
    }

    // Unlocked-canvas keyboard focus: arrows nudge, Esc releases focus.
    // Edit mode keys arrive via EditModeChromeWindow instead.
    Keys.onPressed: event => {
        if (MatusEditMode.active || MatusState.desktopWidgetEditing)
            return
        if (event.key === Qt.Key_Escape) {
            event.accepted = true
            MatusEditMode.clearSelection()
        } else {
            event.accepted = root.nudgeForKey(event.key, Boolean(event.modifiers & Qt.ShiftModifier))
        }
    }

    // A text input inside any widget takes the keyboard; yield focus to it
    Connections {
        function onDesktopWidgetEditingChanged() {
            if (MatusState.desktopWidgetEditing && MatusEditMode.selectedItem === root)
                MatusEditMode.clearSelection()
        }

        target: MatusState
    }

    // Nudge-burst commit: fires once shortly after the last arrow press
    Timer {
        id: nudgeCommitTimer

        interval: 450
        onTriggered: root.finishNudge()
    }

    // Play pulse anim on lock toggle
    Timer {
        id: pulseTimer

        interval: MatusMotion.durationShort2
        onTriggered: root.pulsing = false
    }

    Behavior on pulseScale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Re-apply the config position when the canvas resizes
    Connections {
        function onWidthChanged() {
            if (!root.dragging && !root.isResizing)
                root.applyConfigPosition()
        }

        function onHeightChanged() {
            if (!root.dragging && !root.isResizing)
                root.applyConfigPosition()
        }

        target: root.canvas
    }

    // Swept-in edit-mode footprint outline
    Rectangle {
        readonly property real _settle: Math.max(0, Math.min(1, (root._editRevealT - 0.45) / 0.55))

        anchors.fill: parent
        anchors.margins: -Math.round(3 * Theming.paddingMultiplier / Math.max(0.2, root.scale))
        radius: Theming.radiusLg
        color: root._isSelected ? Theming.withAlpha(Theming.primary, 0.06) : "transparent"
        border.width: ((root._isSelected ? 2.5 : (wrapperHover.hovered ? 2.0 : 1.5)) * Theming.paddingMultiplier) / Math.max(0.2, root.scale)
        border.color: {
            if (root._isSelected)
                return Theming.primary
            if (wrapperHover.hovered)
                return Theming.withAlpha(Theming.primary, 0.85)
            if (root._settle < 0.99)
                return Theming.withAlpha(Theming.primary, 0.35 + 0.55 * (1 - root._settle))
            return Theming.withAlpha(Theming.surfaceOn, 0.34)
        }
        opacity: MatusEditMode.active ? root._editRevealT : (root._isSelected ? 1.0 : 0.0)
        visible: opacity > 0.001 && !root.dragging

        Behavior on border.color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Corner selection pips behind the sweep
    Repeater {
        model: ((root._isSelected || (MatusEditMode.active && wrapperHover.hovered)) && root._editKnobsIn && !root.dragging) ? ((!root._dragLocked && (root.resizable || root.availableModes.length > 1 || root.settingsRoute !== "")) ? [Qt.point(0, 0), Qt.point(1, 0), Qt.point(0, 1)] : [Qt.point(0, 0), Qt.point(1, 0), Qt.point(0, 1), Qt.point(1, 1)]) : []

        Rectangle {
            required property point modelData

            z: 98
            x: modelData.x * root.width - width / 2
            y: modelData.y * root.height - height / 2
            width: Math.round(10 * Theming.paddingMultiplier)
            height: width
            radius: width / 2
            scale: 1.0 / Math.max(0.2, root.scale)
            color: Theming.primary
            border.width: Math.max(1, Math.round(2 * Theming.paddingMultiplier))
            border.color: Theming.surface
        }
    }

    // Drag interaction surface
    MouseArea {
        id: dragArea

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true
        cursorShape: root._dragLocked ? Qt.ArrowCursor : (root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

        onPressed: mouse => {
            root._dragPressed = false
            root._dragMoved = false
            if (mouse.button !== Qt.LeftButton || root._dragLocked || root.isResizing || !root.canvas)
                return
            root._dragPressed = true
            root._dragOriginCanvas = dragArea.mapToItem(root.canvas, mouse.x, mouse.y)
            root._dragStartVisualX = root.x - root.visualMarginX
            root._dragStartVisualY = root.y - root.visualMarginY
            root._dragOtherRects = root.canvas.otherWrapperRects ? root.canvas.otherWrapperRects(root) : ({
                    horizontal: [],
                    vertical: []
                })
        }

        onPositionChanged: mouse => {
            if (!root._dragPressed || !root.canvas)
                return
            var pos = dragArea.mapToItem(root.canvas, mouse.x, mouse.y)
            var dx = pos.x - root._dragOriginCanvas.x
            var dy = pos.y - root._dragOriginCanvas.y
            var canvasScale = Math.max(0.2, root.canvas.canvasScale !== undefined ? root.canvas.canvasScale : 1.0)
            var threshold = Math.max(4, Qt.styleHints.startDragDistance) / canvasScale
            if (!root._dragging) {
                if (Math.hypot(dx, dy) < threshold)
                    return
                root._dragging = true
                root._dragMoved = true
            }

            var rawVisualX = root._dragStartVisualX + dx
            var rawVisualY = root._dragStartVisualY + dy

            var altHeld = Boolean(mouse.modifiers & Qt.AltModifier)
            var gridSnap = Boolean(mouse.modifiers & Qt.ShiftModifier) && !altHeld
            var tolerance = altHeld ? 0 : (8 / canvasScale)
            var grid = gridSnap ? WidgetSnapping.gridStep(root.canvas.width, root.canvas.height) : ({
                    x: 0,
                    y: 0
                })
            var otherRects = root._dragOtherRects || ({
                    horizontal: [],
                    vertical: []
                })
            var visW = root.width * root.scale
            var visH = root.height * root.scale

            var sx = WidgetSnapping.snapAxis(rawVisualX, visW, root.canvas.width, otherRects.horizontal, tolerance, grid.x)
            var sy = WidgetSnapping.snapAxis(rawVisualY, visH, root.canvas.height, otherRects.vertical, tolerance, grid.y)

            root.x = root.clampX(sx.value + root.visualMarginX)
            root.y = root.clampY(sy.value + root.visualMarginY)

            if (root.canvas.setSnapGuides)
                root.canvas.setSnapGuides(sx.guide, sy.guide)
        }

        onReleased: {
            if (root._dragPressed)
                root._endDrag(false)
        }

        onCanceled: {
            if (root._dragPressed)
                root._endDrag(true)
        }

        onClicked: mouse => {
            if (root._dragMoved) {
                root._dragMoved = false
                return
            }
            if (mouse.button === Qt.RightButton) {
                if (MatusEditMode.active) {
                    if (root.registryId !== "") {
                        MatusSoundService.playUi("widget-select")
                        MatusEditMode.openWidgetMenu(root.registryId, root._sceneRect())
                    }
                } else if (root.canvas) {
                    root.canvas.locked = !root.canvas.locked
                    MatusSoundService.playUi(root.canvas.locked ? "switch-alt-off" : "switch-alt-on")
                    MatusLogger.log("BgW", "Widgets locked: " + root.canvas.locked)
                }
            } else if (MatusEditMode.active && root.registryId !== "") {
                MatusSoundService.playUi("widget-select")
                MatusEditMode.selectWidget(root.registryId)
            } else if (!root._dragLocked) {
                MatusSoundService.playUi("widget-select")
                // Unlocked canvas: click-focus this widget for arrow nudging
                if (MatusEditMode.selectedItem && MatusEditMode.selectedItem !== root)
                    MatusEditMode.selectedItem.finishNudge()
                if (root.registryId !== "")
                    MatusEditMode.selectWidget(root.registryId)
                else
                    MatusEditMode.clearSelection()
                MatusEditMode.selectedItem = root
                MatusState.desktopWidgetFocused = true
                root.forceActiveFocus()
            }
        }

        // Content slot
        Item {
            id: contentSlot

            anchors.fill: parent
        }
    }

    // Footprint outline while arranging
    Rectangle {
        anchors.fill: parent
        visible: root.dragging
        radius: Theming.radiusLg
        color: Theming.withAlpha(Theming.primary, 0.08)
        border.width: Math.max(1, Math.round(2 * Theming.paddingMultiplier))
        border.color: Theming.primary

        // Center crosshair pip to assist manual alignment
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(8 * Theming.paddingMultiplier)
            height: width
            radius: width / 2
            color: Theming.primary
        }
    }

    // Floating percentage readout badge, counter-scaled so it stays 1:1 pixel sharp
    Rectangle {
        id: resizeReadout

        visible: root.isResizing
        opacity: root.isResizing ? 1.0 : 0.0
        z: 100
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: Math.round(10 * Theming.paddingMultiplier) / Math.max(0.001, root.scale)
        scale: 1.0 / Math.max(0.001, root.scale)
        transformOrigin: Item.Bottom

        implicitWidth: readoutText.implicitWidth + Math.round(20 * Theming.paddingMultiplier)
        implicitHeight: readoutText.implicitHeight + Math.round(8 * Theming.paddingMultiplier)
        radius: Theming.radiusPill
        color: Theming.primary

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusText {
            id: readoutText

            anchors.centerIn: parent
            text: Math.round(root.livePreviewScale * 100) + "%"
            size: Theming.fontSizeSmaller
            weight: MatusText.Weight.Medium
            color: Theming.primaryOn
        }
    }

    HoverHandler {
        id: wrapperHover
    }

    // Bottom-right handle cluster: corner resize grip, mode cycle, settings gear
    Item {
        id: handleCluster

        z: 99
        visible: !root._dragLocked && !root.dragging
        opacity: (!MatusEditMode.presented || root._editKnobsIn) && (root._isSelected || wrapperHover.hovered || resizeArea.containsMouse || modeArea.containsMouse || settingsArea.containsMouse || root.isResizing) ? 1.0 : 0.0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -8 / Math.max(0.001, root.scale)
        anchors.bottomMargin: -8 / Math.max(0.001, root.scale)
        scale: 1.0 / Math.max(0.001, root.scale)
        transformOrigin: Item.BottomRight
        width: handleRow.implicitWidth
        height: handleRow.implicitHeight

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        Row {
            id: handleRow

            spacing: 6
            layoutDirection: Qt.RightToLeft

            // Corner resize grip
            Rectangle {
                id: resizeHandle

                visible: root.resizable
                width: 24
                height: 24
                radius: 8
                color: resizeArea.pressed || resizeArea.containsMouse ? Theming.primary : Theming.primaryContainer

                MouseArea {
                    id: resizeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root._dragLocked && !root.dragging
                    preventStealing: true
                    cursorShape: root._dragLocked ? Qt.ArrowCursor : Qt.SizeFDiagCursor

                    onPressed: mouse => root.beginResize(mouse)
                    onPositionChanged: mouse => root.updateResize(mouse)
                    onReleased: root.finishResize()
                    onCanceled: root.finishResize()
                    onDoubleClicked: root.resetScale()

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "open_in_full"
                        font.pixelSize: 15
                        color: resizeArea.pressed || resizeArea.containsMouse ? Theming.primaryOn : Theming.primaryContainerOn
                    }
                }
            }

            // Layout mode cycle button
            Rectangle {
                id: modeHandle

                visible: root.availableModes.length > 1
                width: 24
                height: 24
                radius: 8
                color: modeArea.pressed || modeArea.containsMouse ? Theming.primary : Theming.primaryContainer

                MouseArea {
                    id: modeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root._dragLocked && !root.dragging
                    cursorShape: root._dragLocked ? Qt.ArrowCursor : Qt.PointingHandCursor

                    onClicked: {
                        MatusSoundService.playUi("widget-snap")
                        root.cycleMode()
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "dashboard_customize"
                        font.pixelSize: 15
                        color: modeArea.pressed || modeArea.containsMouse ? Theming.primaryOn : Theming.primaryContainerOn
                    }
                }
            }

            // Settings gear button
            Rectangle {
                id: settingsHandle

                visible: root.settingsRoute !== ""
                width: 24
                height: 24
                radius: 8
                color: settingsArea.pressed || settingsArea.containsMouse ? Theming.primary : Theming.primaryContainer

                MouseArea {
                    id: settingsArea

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root._dragLocked && !root.dragging
                    cursorShape: root._dragLocked ? Qt.ArrowCursor : Qt.PointingHandCursor

                    onClicked: {
                        if (root.registryId === "") {
                            MatusOverlays.requestOverlay("hub", "toggleWidgetSettings", [root.settingsRoute])
                            return
                        }
                        // Edit mode: gear opens the per-widget config menu
                        if (MatusEditMode.active) {
                            MatusEditMode.openWidgetMenu(root.registryId, root._sceneRect())
                            return
                        }
                        // Canvas: gear enters edit mode with this widget selected
                        MatusEditMode.openEditMode("")
                        if (MatusEditMode.active)
                            MatusEditMode.selectWidget(root.registryId)
                        MatusLogger.log("BgW", "Widget settings requested: entering edit mode for " + root.registryId)
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "settings"
                        font.pixelSize: 15
                        color: settingsArea.pressed || settingsArea.containsMouse ? Theming.primaryOn : Theming.primaryContainerOn
                    }
                }
            }
        }
    }
}

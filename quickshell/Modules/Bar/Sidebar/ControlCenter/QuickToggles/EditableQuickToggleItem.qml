pragma ComponentBehavior: Bound

import "QuickToggleCatalog.js" as QuickToggleCatalog
import "QuickToggleResize.js" as QuickToggleResize
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Edit-mode drag/reorder and resize gesture overlay for quick-toggle delegates.
Item {
    id: root

    required property var target

    property int cornerRadius: Theming.radiusLg
    property bool resizing: false
    property bool resizePressed: false
    property real resizeStartReferenceX: 0
    property real resizeStartReferenceY: 0
    property real resizeStartWidth: 0
    property real resizeStartHeight: 0
    property real previewWidth: 0
    property real previewHeight: 0
    property real resizeOriginX: 0
    property real resizeOriginY: 0
    property real directionX: 0
    property real directionY: 1

    readonly property bool editMode: target ? target.editMode : false
    readonly property bool isUnused: target ? target.isUnused : false
    readonly property bool pageFocused: root.isUnused || !target?.panel || target.pageIndex === target.panel.currentPage
    readonly property var controller: target && target.panel ? target.panel.editController : null
    readonly property bool canResize: target && target.pageIndex >= 0 && !root.isUnused && QuickToggleCatalog.isResizable(target.buttonData?.type ?? "", target.gridColumns)

    // Reorder drag tracking
    property real pressPointerPanelX: 0
    property real pressPointerPanelY: 0
    property real pressItemPanelX: 0
    property real pressItemPanelY: 0
    property bool hasDragged: false

    function resizePointerInStableReference(sourceItem, localX, localY) {
        if (!sourceItem)
            return {
                "x": 0,
                "y": 0
            }
        var reference = root.target && root.target.gridRef ? root.target.gridRef : (root.target && root.target.panel ? root.target.panel : null)
        if (reference && typeof reference.mapFromItem === "function")
            return reference.mapFromItem(sourceItem, localX, localY)
        return {
            "x": localX,
            "y": localY
        }
    }

    function beginResize() {
        if (!root.canResize || !root.controller || root.isUnused)
            return false
        var ok = root.controller.beginResize(root.target.buttonData.id, root.target.pageIndex)
        if (!ok)
            return false
        root.resizeOriginX = root.target.x
        root.resizeOriginY = root.target.y
        root.resizeStartWidth = root.target.width
        root.resizeStartHeight = root.target.height
        root.previewWidth = root.resizeStartWidth
        root.previewHeight = root.resizeStartHeight
        root.resizing = true
        root.resizePressed = true
        return true
    }

    function previewResize(deltaX, deltaY) {
        if (!root.resizing || !root.controller)
            return
        var bounds = QuickToggleResize.bounds(root.target.buttonData.type, root.target.gridColumns)
        var minH = (root.target && root.target.isSliderType && root.target.compactRowHeight) ? root.target.compactRowHeight : root.target.baseCellHeight
        var geometry = QuickToggleResize.pixels(root.resizeStartWidth, root.resizeStartHeight, deltaX, deltaY, root.target.baseCellWidth, root.target.baseCellHeight, root.target.cellSpacing, bounds, minH)
        var dx = geometry.width - root.previewWidth
        var dy = geometry.height - root.previewHeight
        var distance = Math.sqrt(dx * dx + dy * dy)
        if (distance > 0.25) {
            root.directionX = dx / distance
            root.directionY = dy / distance
        }
        root.previewWidth = geometry.width
        root.previewHeight = geometry.height
        root.controller.resizePreviewBottom = root.resizeOriginY + geometry.height

        var spanW = QuickToggleResize.spanFromPixelWidth(geometry.width, root.target.baseCellWidth, root.target.baseCellHeight, root.target.cellSpacing)
        var spanH = QuickToggleResize.spanFromPixelHeight(geometry.height, root.target.baseCellHeight, root.target.cellSpacing)
        var size = QuickToggleResize.candidate(root.target.buttonData.type, spanW, spanH, root.target.gridColumns, [root.controller.candidateSizeW, root.controller.candidateSizeH])
        root.controller.previewResize(size[0], size[1])
    }

    function finishResize() {
        if (!root.resizing)
            return
        if (root.controller)
            root.controller.commitResize()
        root.resizing = false
        root.resizePressed = false
    }

    function cancelResize() {
        if (!root.resizing)
            return
        if (root.controller)
            root.controller.cancel()
        root.resizing = false
        root.resizePressed = false
    }

    anchors.fill: parent
    visible: root.editMode

    // In edit mode: full-tile reorder drag area
    MouseArea {
        id: editInteraction

        anchors.fill: parent
        visible: root.editMode
        enabled: root.editMode && root.pageFocused && !root.resizing
        hoverEnabled: true
        preventStealing: true
        cursorShape: root.target && root.target.isDragging ? Qt.ClosedHandCursor : (root.isUnused ? Qt.PointingHandCursor : Qt.OpenHandCursor)
        acceptedButtons: Qt.LeftButton

        onPressed: event => {
            if (!root.isUnused && !root.controller)
                return
            root.hasDragged = false
            var pointer = root.target.panel ? root.target.panel.mapFromItem(editInteraction, event.x, event.y) : {
                "x": event.x,
                "y": event.y
            }
            var origin = root.target.panel ? root.target.panel.mapFromItem(root.target, 0, 0) : {
                "x": 0,
                "y": 0
            }
            root.pressPointerPanelX = pointer.x
            root.pressPointerPanelY = pointer.y
            root.pressItemPanelX = origin.x
            root.pressItemPanelY = origin.y
        }

        onPositionChanged: event => {
            if (!pressed || root.isUnused)
                return
            var pointer = root.target.panel ? root.target.panel.mapFromItem(editInteraction, event.x, event.y) : {
                "x": event.x,
                "y": event.y
            }
            var dx = pointer.x - root.pressPointerPanelX
            var dy = pointer.y - root.pressPointerPanelY

            if (!root.hasDragged) {
                if (Math.hypot(dx, dy) < 6)
                    return
                root.hasDragged = true
                if (root.controller)
                    root.controller.beginReorder(root.target.buttonData.id, root.target.pageIndex)
            }

            root.target.isDragging = true
            var currentOrigin = root.target.panel ? root.target.panel.mapFromItem(root.target, 0, 0) : {
                "x": 0,
                "y": 0
            }
            root.target.dragOffsetX = root.pressItemPanelX + dx - currentOrigin.x
            root.target.dragOffsetY = root.pressItemPanelY + dy - currentOrigin.y

            var gridRef = root.target.gridRef ? root.target.gridRef : root.target.panel
            var gridPos = gridRef && typeof gridRef.mapFromItem === "function" ? gridRef.mapFromItem(editInteraction, event.x, event.y) : {
                "x": event.x,
                "y": event.y
            }

            if (!root.isUnused && root.controller && root.controller.targetPage === root.target.pageIndex) {
                root.controller.previewReorderAt(root.target.pageIndex, gridPos.x, gridPos.y, root.target.gridMetrics)
            }

            if (root.target.panel && root.target.panel.handleDragScrollRequest) {
                var panelPos = root.target.panel.mapFromItem(editInteraction, event.x, event.y)
                root.target.panel.handleDragScrollRequest(panelPos.x, root.target)
            }
        }

        onReleased: {
            if (root.target.panel && root.target.panel.cancelDragScroll)
                root.target.panel.cancelDragScroll()

            root.target.isDragging = false
            root.target.dragOffsetX = 0
            root.target.dragOffsetY = 0

            if (root.isUnused) {
                if (root.controller)
                    root.controller.addToggle(root.target.buttonData.type, root.target.pageIndex)
                return
            }

            if (root.controller && root.controller.active) {
                if (root.hasDragged) {
                    root.controller.commitReorder()
                } else {
                    root.controller.cancel()
                    root.controller.removeToggle(root.target.buttonData.id)
                }
                return
            }

            if (!root.hasDragged && root.controller) {
                root.controller.removeToggle(root.target.buttonData.id)
            }
        }

        onCanceled: {
            if (root.controller && root.controller.active)
                root.controller.cancel()
            root.target.isDragging = false
            root.target.dragOffsetX = 0
            root.target.dragOffsetY = 0
            root.cancelResize()
        }
    }

    Loader {
        id: editOverlayLoader

        anchors.fill: parent
        active: root.editMode || opacity > 0.01
        opacity: root.editMode ? 1.0 : 0.0
        visible: opacity > 0.01

        sourceComponent: Item {
            QuickToggleResizeHandle {
                id: resizeHandle

                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: -thickness / 2
                anchors.bottomMargin: -thickness / 2
                hitSize: Math.max(38, root.cornerRadius + thickness + 12)
                thickness: Math.max(3.5, Math.min(5, Math.round(root.target.baseCellHeight * 0.07)))
                cornerRadius: root.cornerRadius
                pressed: resizeArea.pressed
                hovered: resizeArea.containsMouse
                opacity: (root.editMode && root.pageFocused && root.canResize && !root.target.isDragging) ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MouseArea {
                    id: resizeArea

                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: Math.max(18, Math.min(22, (root.target ? root.target.width : 56) * 0.38))
                    height: width
                    cursorShape: Qt.SizeFDiagCursor
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton

                    onPressed: event => {
                        var start = root.resizePointerInStableReference(resizeArea, event.x, event.y)
                        if (!root.beginResize()) {
                            event.accepted = false
                            return
                        }
                        root.resizeStartReferenceX = start.x
                        root.resizeStartReferenceY = start.y
                    }
                    onPositionChanged: event => {
                        if (!pressed || !root.resizing)
                            return
                        var current = root.resizePointerInStableReference(resizeArea, event.x, event.y)
                        root.previewResize(current.x - root.resizeStartReferenceX, current.y - root.resizeStartReferenceY)
                    }
                    onReleased: root.finishResize()
                    onCanceled: root.cancelResize()
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: -Math.round(6 * Theming.spacingMultiplier)
                anchors.rightMargin: -Math.round(6 * Theming.spacingMultiplier)
                width: Math.round(20 * Theming.paddingMultiplier)
                height: Math.round(20 * Theming.paddingMultiplier)
                radius: width / 2
                color: Theming.primary
                opacity: (root.editMode && root.isUnused) ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: "add"
                    color: Theming.primaryOn
                    font.pixelSize: Theming.iconSizeSm
                }
            }
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }
}

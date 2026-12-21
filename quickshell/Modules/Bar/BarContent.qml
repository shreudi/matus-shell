pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Modules.Bar.Components
import qs.Modules.Bar.Hitboxes as BarHitboxes
import qs.Modules.Bar.Island
import qs.Modules.Bar.Widgets as BarWidgets // scanner anchor: `as` prevents MediaPlayer type shadowing (IGNORE UNUSED IMPORTS)

Item {
    id: root

    property var shellPanel: null
    property var screen: null

    readonly property alias geometry: geometry
    readonly property alias state: state
    readonly property alias hoverZones: hoverZones
    readonly property alias sectionHitboxes: sectionHitboxes
    readonly property alias dynamicIslandHitbox: dynamicIslandHitbox
    readonly property alias contentArea: contentArea
    readonly property alias dynamicIsland: dynamicIslandLoader.item
    property var deforms: null

    // Null while hidden or split into per-island hitboxes.
    readonly property Item contentMaskItem: (!state.effectiveAutoHide || state.barReveal) && !geometry.isIsolated ? contentArea : null

    readonly property bool dynamicIslandExpanded: dynamicIsland ? (dynamicIsland.isExpanded && !dynamicIsland.notifPopupActive) : false
    readonly property bool needsKeyboardFocus: geometry.isDynamicIslandActive && dynamicIsland && dynamicIsland.isExpanded && dynamicIsland.keyboardEngaged

    readonly property real sectionIslandPadding: Theming.spacingMd
    readonly property bool hasLeftSection: leftSection ? leftSection.contentWidth > 0 : false
    readonly property bool hasMiddleSection: (!geometry.isDynamicIslandActive || geometry.isVertical) && (middleSection ? middleSection.contentWidth > 0 : false)
    readonly property bool hasRightSection: rightSection ? rightSection.contentWidth > 0 : false
    // Along-bar length: contentHeight when vertical, contentWidth when horizontal.
    readonly property real leftSectionAlongSize: hasLeftSection ? ((geometry.isVertical ? leftSection.contentHeight : leftSection.contentWidth) + 2 * sectionIslandPadding) : 0
    readonly property real middleSectionAlongSize: hasMiddleSection ? ((geometry.isVertical ? middleSection.contentHeight : middleSection.contentWidth) + 2 * sectionIslandPadding) : 0
    readonly property real rightSectionAlongSize: hasRightSection ? ((geometry.isVertical ? rightSection.contentHeight : rightSection.contentWidth) + 2 * sectionIslandPadding) : 0

    function getSectionForWidget(widgetId) {
        if (MatusConfig.bar.leftLayout.indexOf(widgetId) >= 0)
            return "left"

        if (MatusConfig.bar.middleLayout.indexOf(widgetId) >= 0)
            return "middle"

        return "right"
    }

    function getWidgetItem(widgetId) {
        if (!widgetId)
            return null

        if (leftSection) {
            const item = leftSection.getWidgetItem(widgetId)
            if (item)
                return item
        }
        if (middleSection) {
            const item = middleSection.getWidgetItem(widgetId)
            if (item)
                return item
        }
        if (rightSection) {
            const item = rightSection.getWidgetItem(widgetId)
            if (item)
                return item
        }
        return null
    }

    // Walk parent chain so repeatable widgets resolve to the right section.
    function getSectionForWidgetItem(item) {
        let node = item
        while (node) {
            if (node === leftSection)
                return "left"

            if (node === middleSection)
                return "middle"

            if (node === rightSection)
                return "right"

            node = node.parent
        }
        return "right"
    }

    function getWidgetUrl(widgetId) {
        if (widgetId.includes("/") || widgetId.includes("\\") || widgetId.includes("..")) {
            MatusLogger.warn("Bar", "Rejected widget id with path separators: " + widgetId)
            return ""
        }
        const formatted = widgetId.charAt(0).toUpperCase() + widgetId.slice(1)
        return Qt.resolvedUrl("Widgets/" + formatted + ".qml")
    }

    function isWidgetVisible(widgetId) {
        switch (widgetId) {
        case "audioVisualiser":
            return MatusAudioService.hasOutput && MatusCavaService.enabled
        default:
            return true
        }
    }

    anchors.fill: parent
    z: 2

    Component.onCompleted: {
        MatusOverlays.barContent = root
    }

    // Shared orientation/edge and along/across screen projector.
    BarGeometry {
        id: geometry

        windowWidth: root.width
        windowHeight: root.height
    }

    // Reveal and screen-state owner fed by scalar hover/monitor inputs.
    BarState {
        id: state

        screen: root.screen
        geometry: geometry
        topHovered: hoverZones.topHovered
        contentHovered: contentHoverZone.hovered
        bottomHovered: hoverZones.bottomHovered
        dynamicIslandBridgeHovered: hoverZones.dynamicIslandBridgeHovered
        dynamicIslandHovered: root.dynamicIsland ? root.dynamicIsland.isHovered : false
        dynamicIslandTopHovered: hoverZones.dynamicIslandTopHovered
        dynamicIslandExpanded: root.dynamicIslandExpanded
        dynamicIsland: root.dynamicIsland
    }

    // Edge hover zones owning the hovered flags BarState reads.
    BarHitboxes.BarHoverZones {
        id: hoverZones

        geometry: geometry
        state: state
        contentArea: contentArea
        dynamicIsland: root.dynamicIsland
    }

    // Widget area hosting left, middle, and right sections.
    Item {
        id: contentArea

        readonly property real sideMargin: geometry.frameInset + geometry.sectionIslandSideMargin
        readonly property real windowAlong: geometry.isVertical ? geometry.windowHeight : geometry.windowWidth
        readonly property real alongPos: geometry.isIsolated ? sideMargin : ((geometry.isVertical ? geometry.barRect.y : geometry.barRect.x) + Theming.barPadding)
        readonly property real acrossPos: geometry.startPos + (geometry.edge === BarGeometry.Edge.Start ? Math.floor(Theming.barPadding / 2) : (Theming.barPadding - Math.floor(Theming.barPadding / 2)))
        readonly property real alongSize: geometry.isIsolated ? (windowAlong - 2 * sideMargin) : (geometry.length - 2 * Theming.barPadding)
        readonly property var contentRect: geometry.project({
            alongPos: alongPos,
            acrossPos: acrossPos,
            alongSize: alongSize,
            acrossSize: Theming.barHeight
        })

        z: 2
        visible: !state.effectiveAutoHide || state.barReveal || state.revealProgress > 0
        x: contentRect.x
        y: contentRect.y
        width: contentRect.width
        height: contentRect.height

        // Isolated-section input hitboxes (consumed by ShellMask)
        BarHitboxes.BarSectionHitboxes {
            id: sectionHitboxes

            geometry: geometry
            state: state
            areaAlongSize: contentArea.alongSize
            leftAlongSize: root.leftSectionAlongSize
            middleAlongSize: root.middleSectionAlongSize
            rightAlongSize: root.rightSectionAlongSize
            hasLeft: root.hasLeftSection
            hasMiddle: root.hasMiddleSection
            hasRight: root.hasRightSection
        }

        // Slide layer; HoverHandler lives here so hover tracks content mid-slide.
        Item {
            id: contentLayout

            readonly property var slideRect: geometry.project({
                alongPos: state.alongOffset,
                acrossPos: state.acrossOffset,
                alongSize: contentArea.alongSize,
                acrossSize: Theming.barHeight
            })

            x: slideRect.x
            y: slideRect.y
            width: slideRect.width
            height: slideRect.height

            HoverHandler {
                id: contentHoverZone
            }

            MatusBarSection {
                id: leftSection

                readonly property real sectionPad: (geometry.isFloatIsolated || geometry.isConnectedIsolated) ? root.sectionIslandPadding : (geometry.isTransparent ? 0 : Theming.spacingMd)
                readonly property real sectionAlongSize: geometry.isVertical ? height : width
                readonly property real sectionAcrossSize: geometry.isVertical ? width : height
                readonly property var sectionRect: geometry.project({
                    alongPos: sectionPad,
                    acrossPos: (Theming.barHeight - sectionAcrossSize) / 2,
                    alongSize: sectionAlongSize,
                    acrossSize: sectionAcrossSize
                })

                bar: root
                sectionName: "left"
                layout: MatusConfig.bar.leftLayout
                orientation: geometry.orientation
                x: sectionRect.x
                y: sectionRect.y
            }

            MatusBarSection {
                id: middleSection

                readonly property real sectionAlongSize: geometry.isVertical ? height : width
                readonly property real sectionAcrossSize: geometry.isVertical ? width : height
                readonly property var sectionRect: geometry.project({
                    alongPos: (contentArea.alongSize - sectionAlongSize) / 2,
                    acrossPos: (Theming.barHeight - sectionAcrossSize) / 2,
                    alongSize: sectionAlongSize,
                    acrossSize: sectionAcrossSize
                })

                bar: root
                // Vertical island anchors top-center, so the middle column stays.
                visible: !geometry.isDynamicIslandActive || geometry.isVertical
                sectionName: "middle"
                layout: MatusConfig.bar.middleLayout
                centeredWidget: MatusConfig.bar.middleCenteredWidget
                orientation: geometry.orientation
                x: sectionRect.x
                y: sectionRect.y
            }

            MatusBarSection {
                id: rightSection

                readonly property real sectionPad: (geometry.isFloatIsolated || geometry.isConnectedIsolated) ? root.sectionIslandPadding : (geometry.isTransparent ? 0 : Theming.spacingMd)
                readonly property real sectionAlongSize: geometry.isVertical ? height : width
                readonly property real sectionAcrossSize: geometry.isVertical ? width : height
                readonly property var sectionRect: geometry.project({
                    alongPos: contentArea.alongSize - sectionAlongSize - sectionPad,
                    acrossPos: (Theming.barHeight - sectionAcrossSize) / 2,
                    alongSize: sectionAlongSize,
                    acrossSize: sectionAcrossSize
                })

                bar: root
                sectionName: "right"
                layout: MatusConfig.bar.rightLayout
                orientation: geometry.orientation
                x: sectionRect.x
                y: sectionRect.y
            }
        }
    }

    // Dynamic-island input mask and expanded click-outside catcher
    BarHitboxes.BarDynamicIslandHitbox {
        id: dynamicIslandHitbox

        geometry: geometry
        state: state
        contentArea: contentArea
        dynamicIsland: root.dynamicIsland
        expanded: root.dynamicIslandExpanded
    }

    // Dynamic Island: Loader-gated so it is not constructed when disabled.
    Loader {
        id: dynamicIslandLoader

        active: geometry.isDynamicIslandActive
        // Use anchor centering to avoid jitter while width animates.
        anchors.horizontalCenter: parent.horizontalCenter
        y: dynamicIslandHitbox.hitboxRect.y
        z: 10

        sourceComponent: DynamicIsland {
            bar: root
            deforms: root.deforms

            transform: Translate {
                x: dynamicIslandHitbox.offsetDelta.x
                y: dynamicIslandHitbox.offsetDelta.y
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Adaptive Bento Grid home screen for the Hub chapters
Item {
    id: root

    required property HubState hubState

    readonly property real gridMargin: Math.round(8 * Theming.paddingMultiplier)
    readonly property real gridTopMargin: Math.round(8 * Theming.paddingMultiplier)
    readonly property real gridBottomMargin: Math.round(14 * Theming.paddingMultiplier)
    readonly property real usableWidth: Math.max(360, width - 2 * root.gridMargin)
    readonly property real gridGap: Math.round(12 * Theming.spacingMultiplier)
    readonly property real availableH: Math.max(480, height - 3 * root.gridGap - root.gridTopMargin - root.gridBottomMargin)
    readonly property real row1Height: Math.max(320, Math.round(root.availableH * 0.34))
    readonly property real row2Height: Math.max(220, Math.round(root.availableH * 0.25))
    readonly property real row3Height: Math.max(160, Math.round(root.availableH * 0.24))
    readonly property real row4Height: Math.max(76, Math.round(root.availableH * 0.17))

    // Adaptive horizontal distribution
    readonly property real halfWidth: Math.max(180, Math.floor((root.usableWidth - root.gridGap) / 2))
    readonly property real styleWidth: Math.max(240, Math.round((root.usableWidth - root.gridGap) * 0.58))
    readonly property real widgetsWidth: Math.max(160, root.usableWidth - root.gridGap - root.styleWidth)
    readonly property real lockWidth: root.row3Height
    readonly property real row3RemainWidth: Math.max(140, Math.floor((root.usableWidth - root.lockWidth - 2 * root.gridGap) / 2))
    property bool _destroyed: false

    function resetScroll(): void {
        gridFlickable.contentY = 0
    }

    Component.onCompleted: {
        if (root.visible && root.Window.window && root.Window.window.visible && root.hubState.viewMode === HubState.ViewMode.Home) {
            Qt.callLater(() => {
                if (!root || root._destroyed)
                    return
                if (root.visible && root.Window.window && root.Window.window.visible && root.hubState.viewMode === HubState.ViewMode.Home)
                    cascade.restart()
            })
        } else {
            cascade.reset()
        }
    }

    Component.onDestruction: {
        root._destroyed = true
    }

    onVisibleChanged: {
        if (visible && root.hubState.viewMode === HubState.ViewMode.Home)
            cascade.restart()
        else
            cascade.reset()
    }

    MatusCascade {
        id: cascade

        count: 9
    }

    Connections {
        function onVisibleChanged() {
            const win = root.Window.window
            if (win && win.visible && root.visible && root.hubState.viewMode === HubState.ViewMode.Home)
                cascade.restart()
            else
                cascade.reset()
        }

        target: root.Window.window
    }

    Connections {
        function onViewModeChanged() {
            if (root.hubState.viewMode === HubState.ViewMode.Home) {
                root.resetScroll()
                if (root.visible)
                    cascade.restart()
            }
        }

        function onHomeRequested() {
            root.resetScroll()
        }

        target: root.hubState
    }

    MatusFadeFlickable {
        id: gridFlickable

        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + root.gridTopMargin + root.gridBottomMargin
        boundsBehavior: Flickable.StopAtBounds
        onVisibleChanged: if (visible)
            contentY = 0

        // Base hover sink keeps delivery agent's hoveredLeafItemFound true (see gotchas §14)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        ScrollBar.vertical: MatusScrollBar {
            thickness: Theming.spacingMd
            flickable: gridFlickable
        }

        Column {
            id: contentCol

            x: root.gridMargin
            y: root.gridTopMargin
            width: root.usableWidth
            spacing: root.gridGap

            // Row 1: Style & Theming + Background Widgets (Tallest Hero Row)
            Row {
                width: parent.width
                height: root.row1Height
                spacing: root.gridGap

                // 01 Style & Theming
                HubCardSurface {
                    id: cardStyle

                    width: root.styleWidth
                    height: root.row1Height
                    chapterSlug: "style"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    // Background wallpaper masked to card silhouette
                    ClippingRectangle {
                        id: cardBgMask

                        anchors.fill: parent
                        radius: cardStyle.radius
                        color: cardStyle.tone.bg

                        MatusWallVisual {
                            id: wallVisual

                            anchors.fill: parent
                            poster: true
                            decodeSize: Qt.size(720, 405)
                            path: MatusConfig.wallpaper.enabled ? (MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()) : ""
                            scale: cardStyle.hovered ? 1.03 : 1.0

                            Behavior on scale {
                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }
                        }

                        // Edge softening and container fade layers
                        // Left-to-right fade for icon, title & description contrast
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * 0.65)
                            gradient: Gradient {
                                orientation: Gradient.Horizontal

                                GradientStop {
                                    position: 0.0
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.95)
                                }
                                GradientStop {
                                    position: 0.40
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.78)
                                }
                                GradientStop {
                                    position: 0.75
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.25)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: "transparent"
                                }
                            }
                        }

                        // Bottom-to-top subtle fade
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.round(parent.height * 0.45)
                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: "transparent"
                                }
                                GradientStop {
                                    position: 0.50
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.35)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.85)
                                }
                            }
                        }

                        // Top edge subtle vignette for chapter number
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: Math.round(parent.height * 0.35)
                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.65)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: "transparent"
                                }
                            }
                        }

                        // Right edge subtle fade
                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * 0.16)
                            gradient: Gradient {
                                orientation: Gradient.Horizontal

                                GradientStop {
                                    position: 0.0
                                    color: "transparent"
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Theming.withAlpha(cardStyle.tone.bg, 0.65)
                                }
                            }
                        }
                    }

                    // Foreground content
                    // Top-Left: Chapter Icon
                    MaterialShapeIcon {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: Math.round(20 * Theming.paddingMultiplier)
                        shape: cardStyle.ch.shape ?? MaterialShape.Shape.Flower
                        restShape: cardStyle.ch.shape ?? MaterialShape.Shape.Flower
                        iconName: cardStyle.ch.iconName ?? "palette"
                        iconSize: Math.round(30 * Theming.fontMultiplier)
                        padding: Math.round(18 * Theming.paddingMultiplier)
                        containerColor: cardStyle.tone.acc
                        iconColor: cardStyle.tone.accOn
                    }

                    // Bottom-Left: Title & Description
                    Column {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Math.round(22 * Theming.paddingMultiplier)
                        anchors.right: swatchesPill.left
                        anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusText {
                            width: parent.width
                            text: cardStyle.ch.name ?? ""
                            size: Math.round(24 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: cardStyle.tone.on
                            elide: Text.ElideRight
                        }

                        MatusText {
                            width: parent.width
                            text: cardStyle.ch.desc ?? ""
                            size: Math.round(13 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                            opacity: 0.8
                            color: cardStyle.tone.on
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            lineHeight: 1.2
                            elide: Text.ElideRight
                        }
                    }

                    // Bottom-Right: Color Swatches Glass Pill
                    Rectangle {
                        id: swatchesPill

                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: Math.round(20 * Theming.paddingMultiplier)
                        height: Math.round(42 * Theming.paddingMultiplier)
                        width: swatchRow.implicitWidth + Math.round(20 * Theming.paddingMultiplier)
                        radius: height / 2
                        color: Theming.withAlpha(Theming.scrim, Theming.opacityScrim)

                        Row {
                            id: swatchRow

                            anchors.centerIn: parent
                            spacing: Math.round(8 * Theming.spacingMultiplier)

                            Repeater {
                                model: Theming.isCustomSource ? 1 : 4

                                Item {
                                    id: swatchSlot

                                    required property int index
                                    readonly property bool hasRealSource: !Theming.isCustomSource && MatusMatugenService.sourceColors.length > swatchSlot.index
                                    readonly property bool active: hasRealSource && ((MatusMatugenService.previewSourceIndex >= 0 ? MatusMatugenService.previewSourceIndex : MatusMatugenService.sourceIndex) === swatchSlot.index)
                                    readonly property var colors: {
                                        if (Theming.isCustomSource) {
                                            var _dep = Theming.currentTheme + MatusConfig.theme.customScheme
                                            var _schemes = MatusMatugenService.customSchemes
                                            return MatusMatugenService.customSwatchFor(MatusConfig.theme.customScheme)
                                        }
                                        if (hasRealSource) {
                                            var s = MatusMatugenService.sourceSwatchFor(swatchSlot.index)
                                            if (s && s.length > 0)
                                                return s
                                        }
                                        if (swatchSlot.index === 0)
                                            return [Theming.primary, Theming.secondary, Theming.tertiary]
                                        if (swatchSlot.index === 1)
                                            return [Theming.secondary, Theming.primary, Theming.tertiary]
                                        if (swatchSlot.index === 2)
                                            return [Theming.tertiary, Theming.primary, Theming.secondary]
                                        return [cardStyle.tone.acc, cardStyle.tone.bg, cardStyle.tone.on]
                                    }

                                    width: Math.round(24 * Theming.paddingMultiplier)
                                    height: width

                                    // Active ring indicator (dynamic source index only)
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -Math.round(3 * Theming.paddingMultiplier)
                                        radius: width / 2
                                        color: "transparent"
                                        border.width: Math.round(2 * Theming.paddingMultiplier)
                                        border.color: cardStyle.tone.acc
                                        visible: !Theming.isCustomSource && swatchSlot.active
                                    }

                                    MatusColorSwatch {
                                        anchors.fill: parent
                                        colors: swatchSlot.colors
                                        opacity: (Theming.isCustomSource || swatchSlot.active) ? 1.0 : 0.85
                                        scale: swatchSlot.active ? 1.08 : (swatchHover.hovered ? 1.06 : 1.0)

                                        Behavior on scale {
                                            MatusAnim {
                                                type: MatusAnim.FastEffects
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: swatchHover

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            mouse.accepted = true
                                            MatusSoundService.playUi("ui-click")
                                            if (!Theming.isCustomSource && swatchSlot.hasRealSource)
                                                MatusMatugenService.setSourceIndex(swatchSlot.index)
                                            else
                                                cardStyle.hubState.openRoute("style")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 02 Background Widgets (vertically-oriented portrait card filling row height)
                HubCardSurface {
                    id: cardWidgets

                    // Prominent clock filling ~88% of the card height, positioned in the bottom-right corner (~7/10 visible)
                    readonly property real clockSize: Math.round(cardWidgets.height * 0.88)

                    width: root.widgetsWidth
                    height: root.row1Height
                    chapterSlug: "widgets"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    // 1. Clock Visualiser — clipped to card's rounded corner, positioned at bottom-right (7/10 visible)
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: cardWidgets.radius
                        color: "transparent"

                        HubClockVisual {
                            width: cardWidgets.clockSize
                            height: cardWidgets.clockSize
                            x: cardWidgets.width - Math.round(cardWidgets.clockSize * 0.68)
                            y: cardWidgets.height - Math.round(cardWidgets.clockSize * 0.64)
                            showDate: false
                            tone: cardWidgets.tone
                        }
                    }

                    // 2. Chapter icon at top-left
                    MaterialShapeIcon {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: Math.round(20 * Theming.paddingMultiplier)
                        shape: cardWidgets.ch.shape ?? MaterialShape.Shape.Cookie12Sided
                        restShape: cardWidgets.ch.shape ?? MaterialShape.Shape.Cookie12Sided
                        iconName: cardWidgets.ch.iconName ?? "widgets"
                        iconSize: Math.round(30 * Theming.fontMultiplier)
                        padding: Math.round(18 * Theming.paddingMultiplier)
                        containerColor: cardWidgets.tone.acc
                        iconColor: cardWidgets.tone.accOn
                    }

                    // 3. Info content at bottom-left
                    Column {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Math.round(20 * Theming.paddingMultiplier)
                        width: Math.min(parent.width - Math.round(40 * Theming.paddingMultiplier), Math.max(140, Math.round(cardWidgets.width * 0.54)))
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusText {
                            width: parent.width
                            text: cardWidgets.ch.name ?? ""
                            size: Math.round(24 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: cardWidgets.tone.on
                            wrapMode: Text.WordWrap
                            lineHeight: 1.05
                        }

                        MatusText {
                            width: parent.width
                            text: cardWidgets.width < 250 ? "Desktop canvas & widgets" : (cardWidgets.ch.desc ?? "")
                            size: Math.round(13 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                            opacity: 0.7
                            color: cardWidgets.tone.on
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            lineHeight: 1.15
                        }
                    }
                }
            }

            // Row 2: Status Bar + Dock & Launcher (Illustrated Screens Row)
            Row {
                width: parent.width
                height: root.row2Height
                spacing: root.gridGap

                // 03 Status Bar
                HubCardSurface {
                    id: cardBar

                    width: root.halfWidth
                    height: root.row2Height
                    chapterSlug: "bar"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    // Left-Side: Vertical Floating Status Bar Illustrator
                    HubBarIllustrator {
                        id: barIllustrator

                        anchors.left: parent.left
                        anchors.leftMargin: Math.round(20 * Theming.paddingMultiplier)
                        anchors.verticalCenter: parent.verticalCenter
                        cardHeight: cardBar.height
                        tone: cardBar.tone
                    }

                    // Right-Side Content: Badge top-right, Title & Description right-aligned
                    ColumnLayout {
                        anchors.left: barIllustrator.right
                        anchors.leftMargin: Math.round(24 * Theming.paddingMultiplier)
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(22 * Theming.paddingMultiplier)
                        anchors.top: parent.top
                        anchors.topMargin: Math.round(44 * Theming.paddingMultiplier)
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(22 * Theming.paddingMultiplier)
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        MaterialShapeIcon {
                            Layout.alignment: Qt.AlignRight
                            shape: cardBar.ch.shape ?? MaterialShape.Shape.Clover4Leaf
                            restShape: cardBar.ch.shape ?? MaterialShape.Shape.Clover4Leaf
                            iconName: cardBar.ch.iconName ?? "crop_16_9"
                            iconSize: Math.round(30 * Theming.fontMultiplier)
                            padding: Math.round(16 * Theming.paddingMultiplier)
                            containerColor: cardBar.tone.acc
                            iconColor: cardBar.tone.accOn
                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignRight
                            text: cardBar.ch.name ?? ""
                            size: Math.round(24 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: cardBar.tone.on
                            horizontalAlignment: Text.AlignRight
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: Math.round(cardBar.width * 0.65)
                            text: cardBar.ch.desc ?? ""
                            size: Math.round(14 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                            opacity: 0.75
                            color: cardBar.tone.on
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }
                }

                // 04 Dock & Launcher
                HubCardSurface {
                    id: cardDock

                    width: root.usableWidth - root.gridGap - root.halfWidth
                    height: root.row2Height
                    chapterSlug: "dock"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    // Top-Left: Large Chapter Shape Badge
                    MaterialShapeIcon {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.topMargin: Math.round(20 * Theming.paddingMultiplier)
                        anchors.leftMargin: Math.round(22 * Theming.paddingMultiplier)
                        shape: cardDock.ch.shape ?? MaterialShape.Shape.Cookie9Sided
                        restShape: cardDock.ch.shape ?? MaterialShape.Shape.Cookie9Sided
                        iconName: cardDock.ch.iconName ?? "bottom_drawer"
                        iconSize: Math.round(30 * Theming.fontMultiplier)
                        padding: Math.round(16 * Theming.paddingMultiplier)
                        containerColor: cardDock.tone.acc
                        iconColor: cardDock.tone.accOn
                    }

                    // Top-Right / Upper-Right: Title and Description (right-aligned)
                    ColumnLayout {
                        anchors.top: parent.top
                        anchors.topMargin: Math.round(48 * Theming.paddingMultiplier)
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(22 * Theming.paddingMultiplier)
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusText {
                            Layout.alignment: Qt.AlignRight
                            text: cardDock.ch.name ?? ""
                            size: Math.round(24 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: cardDock.tone.on
                            horizontalAlignment: Text.AlignRight
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: Math.round(cardDock.width * 0.64)
                            text: cardDock.ch.desc ?? ""
                            size: Math.round(14 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                            opacity: 0.75
                            color: cardDock.tone.on
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    // Bottom Dock Illustrator (integrated into bottom edge of card)
                    HubDockIllustrator {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        cardWidth: cardDock.width
                        tone: cardDock.tone
                    }
                }
            }

            // Row 3: Square Lockscreen + Services + System & Devices
            Row {
                width: parent.width
                height: root.row3Height
                spacing: root.gridGap

                // 05 Lockscreen (Square)
                HubCardSurface {
                    id: cardLock

                    width: root.lockWidth
                    height: root.row3Height
                    chapterSlug: "lockscreen"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        MaterialShapeIcon {
                            shape: cardLock.ch.shape ?? MaterialShape.Shape.Cookie6Sided
                            restShape: cardLock.ch.shape ?? MaterialShape.Shape.Cookie6Sided
                            iconName: cardLock.ch.iconName ?? "lock"
                            iconSize: Math.round(26 * Theming.fontMultiplier)
                            padding: Math.round(15 * Theming.paddingMultiplier)
                            containerColor: cardLock.tone.acc
                            iconColor: cardLock.tone.accOn
                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: cardLock.ch.name ?? ""
                            size: Math.round(22 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: cardLock.tone.on
                            elide: Text.ElideRight
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: "Lock & security"
                            size: Math.round(13 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                            opacity: 0.7
                            color: cardLock.tone.on
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }
                }

                // 06 Services
                HubCardSurface {
                    id: cardServices

                    width: root.row3RemainWidth
                    height: root.row3Height
                    chapterSlug: "services"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                        spacing: Math.round(12 * Theming.spacingMultiplier)

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: Math.round(6 * Theming.spacingMultiplier)

                            MaterialShapeIcon {
                                shape: cardServices.ch.shape ?? MaterialShape.Shape.Sunny
                                restShape: cardServices.ch.shape ?? MaterialShape.Shape.Sunny
                                iconName: cardServices.ch.iconName ?? "settings"
                                iconSize: Math.round(26 * Theming.fontMultiplier)
                                padding: Math.round(15 * Theming.paddingMultiplier)
                                containerColor: cardServices.tone.acc
                                iconColor: cardServices.tone.accOn
                            }

                            Item {
                                Layout.fillHeight: true
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: cardServices.ch.name ?? ""
                                size: Math.round(22 * Theming.fontMultiplier)
                                weight: MatusText.Weight.DemiBold
                                color: cardServices.tone.on
                                elide: Text.ElideRight
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: "Night light, idle, game mode"
                                size: Math.round(13 * Theming.fontMultiplier)
                                weight: MatusText.Weight.Medium
                                opacity: 0.7
                                color: cardServices.tone.on
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        // Services Illustrator (Android quick settings M3 shape cluster)
                        HubServicesIllustrator {
                            Layout.alignment: Qt.AlignBottom
                            implicitWidth: Math.min(155, Math.max(110, Math.round(cardServices.width * 0.34)))
                            implicitHeight: Math.round(cardServices.height * 0.62)
                            tone: cardServices.tone
                        }
                    }
                }

                // 07 System & Devices
                HubCardSurface {
                    id: cardDevices

                    width: Math.max(140, root.usableWidth - root.lockWidth - root.row3RemainWidth - 2 * root.gridGap)
                    height: root.row3Height
                    chapterSlug: "devices"
                    hubState: root.hubState
                    cascadeT: cascade.tFor(HubRegistry.chapterIndex(chapterSlug))

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                        spacing: Math.round(12 * Theming.spacingMultiplier)

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: Math.round(6 * Theming.spacingMultiplier)

                            MaterialShapeIcon {
                                shape: cardDevices.ch.shape ?? MaterialShape.Shape.Clover8Leaf
                                restShape: cardDevices.ch.shape ?? MaterialShape.Shape.Clover8Leaf
                                iconName: cardDevices.ch.iconName ?? "devices_other"
                                iconSize: Math.round(26 * Theming.fontMultiplier)
                                padding: Math.round(15 * Theming.paddingMultiplier)
                                containerColor: cardDevices.tone.acc
                                iconColor: cardDevices.tone.accOn
                            }

                            Item {
                                Layout.fillHeight: true
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: cardDevices.ch.name ?? ""
                                size: Math.round(22 * Theming.fontMultiplier)
                                weight: MatusText.Weight.DemiBold
                                color: cardDevices.tone.on
                                elide: Text.ElideRight
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: "Display, network, audio, bluetooth"
                                size: Math.round(13 * Theming.fontMultiplier)
                                weight: MatusText.Weight.Medium
                                opacity: 0.7
                                color: cardDevices.tone.on
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        // Devices Hub Illustrator (Android quick settings M3 shape cluster)
                        HubDevicesIllustrator {
                            Layout.alignment: Qt.AlignBottom
                            implicitWidth: Math.min(157, Math.max(110, Math.round(cardDevices.width * 0.34)))
                            implicitHeight: Math.round(cardDevices.height * 0.63)
                            tone: cardDevices.tone
                        }
                    }
                }
            }

            // Row 4: Strip Cards for Plugins + About & Updates
            Row {
                width: parent.width
                height: root.row4Height
                spacing: root.gridGap

                // 08 Plugins (Strip Card)
                StripCard {
                    id: cardPlugins

                    chapterSlug: "plugins"
                }

                // 09 About & Updates (Strip Card)
                StripCard {
                    id: cardAbout

                    chapterSlug: "about"
                    width: root.usableWidth - root.gridGap - root.halfWidth
                }
            }
        }
    }

    component StripCard: HubCardSurface {
        id: stripRoot

        width: root.halfWidth
        height: root.row4Height
        hubState: root.hubState
        cascadeT: cascade.tFor(HubRegistry.chapterIndex(stripRoot.chapterSlug))

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(20 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(52 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignVCenter
                shape: stripRoot.ch.shape ?? MaterialShape.Shape.Cookie4Sided
                restShape: stripRoot.ch.shape ?? MaterialShape.Shape.Cookie4Sided
                iconName: stripRoot.ch.iconName ?? "extension"
                iconSize: Math.round(24 * Theming.fontMultiplier)
                padding: Math.round(13 * Theming.paddingMultiplier)
                containerColor: stripRoot.tone.acc
                iconColor: stripRoot.tone.accOn
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: stripRoot.ch.name ?? ""
                    size: Math.round(20 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    color: stripRoot.tone.on
                    elide: Text.ElideRight
                }

                MatusText {
                    Layout.fillWidth: true
                    text: stripRoot.ch.desc ?? ""
                    size: Math.round(13 * Theming.fontMultiplier)
                    weight: MatusText.Weight.Medium
                    opacity: 0.7
                    color: stripRoot.tone.on
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
    }
}

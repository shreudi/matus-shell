pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

PanelWindow {
    id: root

    property bool previewOpen: false
    property int snipEpoch: 0
    property int snipWidth: 0
    property int snipHeight: 0
    property string cropPath: ""

    property bool _isHiding: false
    property bool _entered: false

    readonly property bool _active: root.previewOpen || root._isHiding
    readonly property bool _isHovered: cardHoverSink.containsMouse || saveMa.containsMouse || editBtn.hovered || dismissMa.containsMouse

    readonly property bool _flipRight: MatusConfig.appearance.notifPosition === "bottom-left"
    readonly property bool _isBarBottom: MatusConfig.bar.position === "bottom"
    readonly property bool _isVerticalBar: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"
    readonly property bool _isLeftBar: MatusConfig.bar.position === "left"
    readonly property var _barGeometry: (MatusOverlays.barContent && MatusOverlays.barContent.geometry) ? MatusOverlays.barContent.geometry : null
    readonly property var _barState: (MatusOverlays.barContent && MatusOverlays.barContent.state) ? MatusOverlays.barContent.state : null
    readonly property bool _barRevealed: root._barState ? root._barState.barReveal : (MatusConfig.bar.autoHide !== "always")
    readonly property real _barRevealProgress: (root._barState && root._barState.revealProgress !== undefined) ? root._barState.revealProgress : (root._barRevealed ? 1 : 0)
    readonly property bool _dynamicIslandPillActive: root._barGeometry ? root._barGeometry.isDynamicIslandPill : (MatusConfig.bar.island.enabled && MatusConfig.bar.islandStyle !== "notch" && (MatusConfig.bar.mode === "transparent" || (MatusConfig.bar.mode === "float" && MatusConfig.bar.floatStyle === "isolated")))
    readonly property real _dynamicIslandFarEdge: root._barGeometry ? root._barGeometry.dynamicIslandFarEdge : (MatusConfig.bar.island.edgeMargin + Math.floor(Theming.barPadding / 2) + (Theming.barHeight + Theming.islandHeight) / 2)
    readonly property int _barClearance: root._isBarBottom ? Math.round(Math.max(Theming.barHeight + Theming.barPadding + ((MatusConfig.bar.mode === "float" || MatusConfig.bar.mode === "transparent") ? MatusConfig.bar.floatEdgeMargin : 0), root._dynamicIslandPillActive ? root._dynamicIslandFarEdge : 0)) : 0
    // Keep surface height fixed across bar reveals; shift card.y instead
    readonly property int _effectiveBarClearance: Math.round(root._barClearance * root._barRevealProgress)
    readonly property int _sideBarClearance: root._isVerticalBar ? Math.round(Theming.barHeight + Theming.barPadding + ((MatusConfig.bar.mode === "float" || MatusConfig.bar.mode === "transparent") ? MatusConfig.bar.floatEdgeMargin : 0)) : 0
    readonly property int _effectiveSideBarClearance: Math.round(root._sideBarClearance * root._barRevealProgress)
    // Reserve full side-bar clearance so PanelWindow width never resizes on reveal
    readonly property int _sideBarClearancePadding: (root._isVerticalBar && ((!root._flipRight && root._isLeftBar) || (root._flipRight && !root._isLeftBar))) ? root._sideBarClearance : 0
    readonly property int _edgeMargin: Theming.spacingLg + (MatusConfig.bar.mode === "connected" ? MatusConfig.bar.connectedFrameThickness : 0)
    readonly property int _overshootBuffer: 40 * Theming.paddingMultiplier
    readonly property int _maxPreviewWidth: Math.round(320 * Theming.paddingMultiplier)
    readonly property int _maxPreviewHeight: Math.round(220 * Theming.paddingMultiplier)
    readonly property int _cardSpacing: Math.round(8 * Theming.spacingMultiplier)
    readonly property int _borderWidth: Math.round(2 * Theming.paddingMultiplier)
    readonly property real _previewAspect: (root.snipWidth > 0 && root.snipHeight > 0) ? (root.snipWidth / root.snipHeight) : (16 / 9)
    readonly property int _previewW: Math.round(Math.min(root._maxPreviewWidth, root._maxPreviewHeight * root._previewAspect))
    readonly property int _previewH: Math.round(root._previewW / root._previewAspect)
    readonly property int _editBtnSize: Math.round(54 * Theming.paddingMultiplier)
    readonly property int _toolbarBtnHeight: Math.round(44 * Theming.paddingMultiplier)
    readonly property int _toolbarPadding: Math.round(6 * Theming.paddingMultiplier)
    readonly property int _toolbarSpacing: Math.round(8 * Theming.spacingMultiplier)
    readonly property int _toolbarH: root._toolbarBtnHeight + root._toolbarPadding * 2
    readonly property real _screenW: root.screen ? root.screen.width : 1920
    readonly property real _screenH: root.screen ? root.screen.height : 1080
    readonly property real _windowScreenX: root._flipRight ? (root._screenW - root.width) : 0
    readonly property real _windowScreenY: root._screenH - root._edgeMargin - root.height

    signal saveRequested
    signal editRequested
    signal dismissRequested
    signal closeFinished

    visible: root._active
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.namespace: "matushell:snippreview"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors.bottom: true
    anchors.left: !root._flipRight
    anchors.right: root._flipRight
    margins.left: 0
    margins.right: 0
    margins.bottom: root._edgeMargin

    implicitWidth: card.implicitWidth + root._edgeMargin + root._overshootBuffer + root._sideBarClearancePadding
    implicitHeight: card.implicitHeight + root._barClearance

    mask: Region {
        item: card
    }

    onPreviewOpenChanged: {
        if (root.previewOpen) {
            hideTimer.stop()
            root._isHiding = false
        } else {
            root._isHiding = true
            hideTimer.restart()
        }
    }

    Component.onCompleted: Qt.callLater(function () {
        if (root.previewOpen)
            root._entered = true
    })

    Timer {
        id: hideTimer

        interval: MatusMotion.durationDefaultSpatial + 50
        onTriggered: {
            root._isHiding = false
            root.closeFinished()
        }
    }

    // Auto-dismiss timer (paused on hover)
    Timer {
        interval: 6000
        running: root.previewOpen && !root._isHovered
        onTriggered: root.dismissRequested()
    }

    // Preview toast container
    Item {
        id: card

        width: implicitWidth
        height: implicitHeight
        implicitWidth: Math.max(root._previewW + root._borderWidth * 2, toolbarContainer.Layout.preferredWidth + root._editBtnSize + Math.round(8 * Theming.paddingMultiplier))
        implicitHeight: root._previewH + root._borderWidth * 2 + root._cardSpacing + root._toolbarH

        x: (root.previewOpen && root._entered) ? (root._flipRight ? parent.width - width - root._edgeMargin - (root._isVerticalBar && !root._isLeftBar ? root._effectiveSideBarClearance : 0) : root._edgeMargin + (root._isVerticalBar && root._isLeftBar ? root._effectiveSideBarClearance : 0)) : (root._flipRight ? parent.width + Theming.spacingLg : -width - Theming.spacingLg)
        y: root._barClearance - root._effectiveBarClearance

        Behavior on x {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }

        MouseArea {
            id: cardHoverSink

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: root._cardSpacing

            // Screenshot preview card
            Item {
                Layout.preferredWidth: root._previewW + root._borderWidth * 2
                Layout.preferredHeight: root._previewH + root._borderWidth * 2
                Layout.alignment: Qt.AlignLeft

                Rectangle {
                    id: outerFrame

                    anchors.fill: parent
                    radius: Theming.radiusLg
                    color: Theming.mix(Theming.primaryContainer, Theming.primary, 0.4)
                }

                Rectangle {
                    id: imageCardBg

                    anchors.fill: parent
                    anchors.margins: root._borderWidth
                    radius: Math.max(0, Theming.radiusLg - root._borderWidth)
                    color: Theming.liquidGlassActive ? "transparent" : Theming.surfaceContainer
                    opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity

                    MatusLiquidGlass {
                        anchors.fill: parent
                        visible: Theming.liquidGlassActive
                        radius: imageCardBg.radius
                        tint: Theming.surfaceContainer
                        screenX: root._windowScreenX + card.x + root._borderWidth
                        screenY: root._windowScreenY + card.y + root._borderWidth
                    }
                }

                ClippingRectangle {
                    id: imageCropWrapper

                    anchors.fill: parent
                    anchors.margins: root._borderWidth
                    radius: Math.max(0, Theming.radiusLg - root._borderWidth)
                    color: "transparent"

                    Image {
                        id: thumbImage

                        anchors.fill: parent
                        source: (root.cropPath !== "" && root.snipEpoch > 0 && (root.previewOpen || root._isHiding)) ? "file://" + root.cropPath + "?t=" + root.snipEpoch : ""
                        sourceSize: Qt.size(root._previewW * 2, root._previewH * 2)
                        cache: false
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        visible: status === Image.Ready
                        onStatusChanged: {
                            if (status === Image.Error)
                                MatusLogger.error("Snip", "Preview image failed to load: " + source)
                        }
                    }
                }
            }

            // Bottom toolbar pill
            Item {
                id: toolbarContainer

                Layout.preferredHeight: root._toolbarH
                Layout.preferredWidth: toolbarRow.implicitWidth + root._toolbarPadding * 2
                Layout.alignment: Qt.AlignLeft

                Rectangle {
                    id: toolbarBg

                    anchors.fill: parent
                    radius: height / 2
                    color: Theming.liquidGlassActive ? "transparent" : Theming.surfaceContainer
                    opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity

                    MatusLiquidGlass {
                        anchors.fill: parent
                        visible: Theming.liquidGlassActive
                        radius: toolbarBg.radius
                        tint: Theming.surfaceContainer
                        screenX: root._windowScreenX + card.x
                        screenY: root._windowScreenY + card.y + root._previewH + root._borderWidth * 2 + root._cardSpacing
                    }
                }

                RowLayout {
                    id: toolbarRow

                    anchors.fill: parent
                    anchors.margins: root._toolbarPadding
                    spacing: root._toolbarSpacing

                    // Save button
                    Rectangle {
                        id: saveBtn

                        Layout.preferredHeight: root._toolbarBtnHeight
                        implicitWidth: saveRow.implicitWidth + Math.round(24 * Theming.paddingMultiplier)
                        radius: root._toolbarBtnHeight / 2
                        color: saveMa.pressed ? Theming.mix(Theming.primaryContainer, Theming.primaryContainerOn, 0.75) : (saveMa.containsMouse ? Theming.mix(Theming.primaryContainer, Theming.primaryContainerOn, 0.88) : Theming.primaryContainer)

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        RowLayout {
                            id: saveRow

                            anchors.centerIn: parent
                            spacing: Theming.spacingSm

                            MatusIcon {
                                text: "save"
                                font.pixelSize: Theming.iconSize
                                color: Theming.primaryContainerOn
                            }

                            MatusText {
                                text: "Save"
                                size: Theming.fontSizeNormal
                                weight: MatusText.Weight.DemiBold
                                color: Theming.primaryContainerOn
                            }
                        }

                        MouseArea {
                            id: saveMa

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.saveRequested()
                        }
                    }

                    // Dismiss button
                    Rectangle {
                        id: dismissBtn

                        Layout.preferredWidth: root._toolbarBtnHeight
                        Layout.preferredHeight: root._toolbarBtnHeight
                        radius: root._toolbarBtnHeight / 2
                        color: dismissMa.containsMouse ? Theming.withAlpha(Theming.error, Theming.opacityHover) : Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)

                        MatusIcon {
                            anchors.centerIn: parent
                            text: "close"
                            font.pixelSize: Theming.iconSize
                            color: dismissMa.containsMouse ? Theming.error : Theming.surfaceOn
                        }

                        MouseArea {
                            id: dismissMa

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.dismissRequested()
                        }
                    }
                }

                // Edit button
                MatusIconButton {
                    id: editBtn

                    anchors.left: toolbarContainer.right
                    anchors.leftMargin: Math.round(8 * Theming.paddingMultiplier)
                    anchors.verticalCenter: toolbarContainer.verticalCenter
                    onClicked: root.editRequested()

                    buttonSize: root._editBtnSize
                    iconName: "edit"
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Square
                    engage: MatusIconButton.Engage.Morph
                    bgColor: hovered ? Theming.primary : Theming.primaryContainer
                    hoverColor: hovered ? Theming.mix(Theming.primaryOn, Theming.primary, Theming.opacityHover) : Theming.mix(Theming.primaryContainerOn, Theming.primaryContainer, Theming.opacityHover)
                    iconColor: hovered ? Theming.primaryOn : Theming.primaryContainerOn
                    rippleColor: hovered ? Theming.primaryOn : Theming.primary
                }
            }
        }
    }
}

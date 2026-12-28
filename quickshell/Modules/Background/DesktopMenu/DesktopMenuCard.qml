pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Visual

// Right-click desktop menu card anchored at cursor
Item {
    id: root

    property bool canEditDesktop: true
    property bool closing: false

    readonly property int _rowWidth: Math.round(256 * Theming.paddingMultiplier)
    readonly property int _cardPad: Math.round(8 * Theming.paddingMultiplier)

    property bool _isOpen: false

    signal exitFinished

    function beginEnter() {
        Qt.callLater(function () {
            if (root.closing)
                return
            root._isOpen = true
        })
    }

    implicitWidth: cardBg.width
    implicitHeight: cardBg.height
    width: implicitWidth
    height: implicitHeight

    onClosingChanged: {
        if (root.closing) {
            if (cardBg.opacity <= 0.001 && !opacityAnim.running)
                root.exitFinished()
            else
                root._isOpen = false
        }
    }

    on_IsOpenChanged: {
        if (root._isOpen) {
            scaleAnim.stop()
            cardBg.scale = 0.82
            scaleAnim.start()
        } else {
            scaleAnim.stop()
        }
    }

    Rectangle {
        id: cardBg

        width: menuColumn.width + 2 * root._cardPad
        height: menuColumn.height + 2 * root._cardPad
        radius: Theming.radiusLg
        color: Theming.liquidGlassActive ? "transparent" : Theming.shellSurface
        border.width: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
        border.color: Theming.shellBorderColor
        opacity: root._isOpen ? 1 : 0
        scale: 0.82
        transformOrigin: Item.Center

        MatusLiquidGlass {
            anchors.fill: parent
            visible: Theming.liquidGlassActive
            radius: cardBg.radius
            screenX: root.x
            screenY: root.y
        }

        MatusAnim {
            id: scaleAnim

            target: cardBg
            property: "scale"
            to: 1.0
            type: MatusAnim.DefaultSpatial
        }

        Behavior on opacity {
            MatusAnim {
                id: opacityAnim

                type: MatusAnim.FastEffects
                onRunningChanged: {
                    if (!running && !root._isOpen && root.closing)
                        root.exitFinished()
                }
            }
        }

        Column {
            id: menuColumn

            anchors.centerIn: parent
            spacing: Math.round(2 * Theming.spacingMultiplier)

            // Current wallpaper header with active palette tiles beside it
            Item {
                width: root._rowWidth
                height: Math.round(80 * Theming.paddingMultiplier)
                visible: MatusConfig.wallpaper.enabled

                Row {
                    anchors.fill: parent
                    anchors.margins: Math.round(6 * Theming.paddingMultiplier)
                    spacing: Math.round(4 * Theming.paddingMultiplier)

                    ClippingRectangle {
                        width: Math.round(112 * Theming.paddingMultiplier)
                        height: parent.height
                        radius: Theming.radiusSm
                        color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

                        MatusWallVisual {
                            anchors.fill: parent
                            path: MatusWallpaperService.currentPath
                        }
                    }

                    // Active palette: direct theme roles, widest first
                    Rectangle {
                        width: Math.round(56 * Theming.paddingMultiplier)
                        height: parent.height
                        radius: Theming.radiusSm
                        color: Theming.primary
                    }

                    Rectangle {
                        width: Math.round(40 * Theming.paddingMultiplier)
                        height: parent.height
                        radius: Theming.radiusSm
                        color: Theming.primaryContainer
                    }

                    Rectangle {
                        width: Math.round(24 * Theming.paddingMultiplier)
                        height: parent.height
                        radius: Theming.radiusSm
                        color: Theming.secondaryContainer
                    }
                }
            }

            Item {
                width: 1
                height: Theming.spacingSm
                visible: MatusConfig.wallpaper.enabled
            }

            // Edit Desktop (primary screen only for v1)
            MatusConnectedRow {
                width: root._rowWidth
                visible: root.canEditDesktop
                first: true
                active: true
                nudgeOnHover: false
                iconName: "edit"
                title: "Edit Desktop"
                onClicked: {
                    var targetScreen = MatusEditMode.desktopMenuScreen
                    MatusEditMode.finishDesktopMenuClose()
                    MatusEditMode.openEditMode(targetScreen)
                }
            }

            // Edit Style
            MatusConnectedRow {
                width: root._rowWidth
                first: !root.canEditDesktop
                active: true
                nudgeOnHover: false
                iconName: "palette"
                title: "Edit Style"
                onClicked: {
                    MatusEditMode.finishDesktopMenuClose()
                    MatusOverlays.requestOverlay("hub", "openRoute", ["style"])
                }
            }

            // Change wallpaper
            MatusConnectedRow {
                width: root._rowWidth
                active: true
                nudgeOnHover: false
                iconName: "wallpaper"
                title: "Change Wallpaper"
                onClicked: {
                    MatusEditMode.finishDesktopMenuClose()
                    MatusOverlays.requestOverlay("hub", "toggleWallpaperPicker")
                }
            }

            // Settings
            MatusConnectedRow {
                width: root._rowWidth
                last: true
                active: true
                nudgeOnHover: false
                iconName: "settings"
                title: "Settings"
                onClicked: {
                    MatusEditMode.finishDesktopMenuClose()
                    MatusOverlays.requestOverlay("hub")
                }
            }
        }
    }
}

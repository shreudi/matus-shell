pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Interactive dock look preview: live silhouette + icon rendering with mode/style pickers.
MatusConnectedRect {
    id: root

    property var tone: null

    readonly property bool _enabled: MatusConfig.dock.enabled
    readonly property bool _material: MatusConfig.dock.style === "material"
    readonly property real _plateSize: MatusConfig.dock.iconSize + Math.round(10 * Theming.paddingMultiplier)
    readonly property real _dockInnerH: root._material ? root._plateSize : MatusConfig.dock.iconSize
    readonly property real _dockBodyH: root._dockInnerH + 2 * Math.round(9 * Theming.paddingMultiplier)
    readonly property real _dockBodyW: Math.max(itemsRow.implicitWidth + 2 * Math.round(14 * Theming.paddingMultiplier), Math.round(240 * Theming.paddingMultiplier))
    readonly property int _activeIdx: 2
    readonly property real _iconPixel: root._material ? MatusConfig.dock.iconSize * 0.55 : MatusConfig.dock.iconSize * 0.62

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool _compact: QsWindow.window?.compactRows ?? false

    // Fake app tiles for the preview strip
    readonly property var _tiles: ["folder", "terminal", "music_note", "image", "mail", "chat_bubble"]

    signal modeSelected(string mode)
    signal styleSelected(string style)

    Layout.fillWidth: true
    implicitHeight: root._compact ? Math.round(470 * Theming.paddingMultiplier) : Math.round(410 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "dock_to_bottom"
            title: "Dock look"
            subtitle: !root._enabled ? "Dock is disabled" : (MatusConfig.dock.mode === "float" ? "Floating above the screen edge" : "Merged into the screen edge") + " · " + (root._material ? "Material shape chips, monochrome-tinted" : "Plain icons with hover highlight")
            tone: root.effTone
        }

        // Mini screen stage at real pixel scale so icon size, spacing, margins
        // and radii map 1:1 from the steppers below.
        ClippingRectangle {
            id: stage

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root._compact ? Math.round(140 * Theming.paddingMultiplier) : Math.round(190 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            // Disabled placeholder
            ColumnLayout {
                anchors.centerIn: parent
                visible: !root._enabled
                spacing: Theming.spacingSm

                MaterialWatermark {
                    Layout.alignment: Qt.AlignHCenter
                    color: Theming.withAlpha(root.effTone.on, 0.16)
                }

                MatusText {
                    text: "Dock is disabled"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: root.effTone.on
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Dock body — float pill or edge-connected silhouette with concave fillets
            Item {
                id: dockBody

                readonly property bool _float: MatusConfig.dock.mode === "float"
                // Connected fillet follows roundCornerRadius (DrawerBackground's
                // fuse radius); the float pill corner uses floatRadius instead.
                readonly property real _fillet: Math.min(MatusConfig.dock.roundCornerRadius, height / 2)
                readonly property real _edgeGap: Math.min(MatusConfig.dock.floatEdgeMargin, stage.height - height)

                visible: root._enabled
                width: root._dockBodyW
                height: root._dockBodyH
                x: (stage.width - width) / 2
                y: _float ? stage.height - height - _edgeGap : stage.height - height
                scale: Math.min(1.0, (stage.width - Math.round(24 * Theming.paddingMultiplier)) / Math.max(1, width + (_float ? 0 : 2 * _fillet)))
                transformOrigin: Item.Bottom

                Behavior on width {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on height {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on x {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                // Concave fillets extend past the body on both sides; the body's
                // screen-facing corners stay at the fixed drawer radius.
                MatusConcavedRect {
                    opacity: dockBody._float ? 0 : 1
                    visible: opacity > 0

                    x: -dockBody._fillet
                    width: parent.width + 2 * dockBody._fillet
                    height: parent.height
                    color: Theming.surface
                    bodyX: dockBody._fillet
                    bodyY: 0
                    bodyWidth: parent.width
                    bodyHeight: parent.height
                    topLeftRadius: Theming.radiusLg
                    topRightRadius: Theming.radiusLg
                    bottomLeftRadius: 0
                    bottomRightRadius: 0
                    fillets: [
                        {
                            "x": 0,
                            "y": height - dockBody._fillet,
                            "size": dockBody._fillet,
                            "corner": MatusConcavedRect.CornerEnum.BottomRight
                        },
                        {
                            "x": dockBody._fillet + parent.width,
                            "y": height - dockBody._fillet,
                            "size": dockBody._fillet,
                            "corner": MatusConcavedRect.CornerEnum.BottomLeft
                        }
                    ]

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                Rectangle {
                    opacity: dockBody._float ? 1 : 0
                    visible: opacity > 0
                    anchors.fill: parent
                    radius: Math.min(MatusConfig.dock.floatRadius, height / 2)
                    color: Theming.surface

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    Behavior on radius {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }
                }

                // Dock icon row — pin button, app tiles, launcher opener
                Row {
                    id: itemsRow

                    anchors.centerIn: parent
                    spacing: MatusConfig.dock.iconSpacing

                    Behavior on spacing {
                        MatusAnim {
                            type: MatusAnim.DefaultSpatial
                        }
                    }

                    // Pin button
                    PreviewIconButton {
                        visible: MatusConfig.dock.showPinButton
                        glyph: "keep"
                        plateColor: MatusConfig.dock.pinned ? Theming.primary : Theming.primaryContainer
                        iconColor: root._material ? (MatusConfig.dock.pinned ? Theming.primaryOn : Theming.primaryContainerOn) : root.effTone.on
                    }

                    // Divider: pin action to app list
                    PreviewDivider {
                        visible: MatusConfig.dock.showPinButton
                    }

                    Repeater {
                        model: root._tiles

                        delegate: Item {
                            id: tile

                            required property var modelData
                            required property int index

                            readonly property bool _active: index === root._activeIdx

                            width: root._material ? root._plateSize : MatusConfig.dock.iconSize
                            height: root._dockInnerH

                            Behavior on width {
                                MatusAnim {
                                    type: MatusAnim.DefaultSpatial
                                }
                            }

                            Behavior on height {
                                MatusAnim {
                                    type: MatusAnim.DefaultSpatial
                                }
                            }

                            // Material shape plate behind the icon
                            MaterialShape {
                                opacity: root._material ? 1 : 0
                                visible: opacity > 0
                                anchors.centerIn: parent
                                implicitSize: tile._active ? root._plateSize : root._plateSize - Math.round(4 * Theming.paddingMultiplier)
                                shape: tile._active ? MaterialShape.Shape.Cookie9Sided : MaterialShape.Shape.Square
                                color: tile._active ? root.effTone.acc : Theming.withAlpha(root.effTone.acc, 0.30)

                                Behavior on opacity {
                                    MatusAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }

                                Behavior on implicitSize {
                                    MatusAnim {
                                        type: MatusAnim.DefaultSpatial
                                    }
                                }

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusIcon {
                                anchors.centerIn: parent

                                text: tile.modelData
                                font.pixelSize: root._iconPixel
                                color: tile._active ? (root._material ? root.effTone.accOn : root.effTone.acc) : (root._material ? root.effTone.acc : root.effTone.on)

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }
                        }
                    }

                    // Divider: app list to launcher opener
                    PreviewDivider {
                        visible: MatusConfig.dock.showLauncherButton
                    }

                    // Launcher button
                    PreviewIconButton {
                        visible: MatusConfig.dock.showLauncherButton
                        glyph: "apps"
                        plateColor: Theming.primaryContainer
                        iconColor: root._material ? Theming.primaryContainerOn : root.effTone.on
                    }
                }
            }
        }

        // Mode & style pickers side by side in Hub, stacked in compact drawer
        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Math.round(6 * Theming.spacingMultiplier)
            columns: root._compact ? 1 : 2
            columnSpacing: Math.round(12 * Theming.spacingMultiplier)
            rowSpacing: Math.round(8 * Theming.spacingMultiplier)

            HubOptionGrid {
                Layout.fillWidth: true
                tone: root.effTone
                title: "Mode"
                columns: 2
                tileHeight: Math.round(72 * Theming.paddingMultiplier)
                currentValue: MatusConfig.dock.mode
                model: [
                    {
                        "label": "Float",
                        "value": "float",
                        "icon": "crop_16_9"
                    },
                    {
                        "label": "Connected",
                        "value": "connected",
                        "icon": "line_curve"
                    }
                ]
                onSelected: function (value) {
                    root.modeSelected(value)
                }
            }

            HubOptionGrid {
                Layout.fillWidth: true
                tone: root.effTone
                title: "Style"
                columns: 2
                tileHeight: Math.round(72 * Theming.paddingMultiplier)
                currentValue: MatusConfig.dock.style
                model: [
                    {
                        "label": "Simple",
                        "value": "simple",
                        "icon": "grid_view"
                    },
                    {
                        "label": "Material",
                        "value": "material",
                        "icon": "cookie"
                    }
                ]
                onSelected: function (value) {
                    root.styleSelected(value)
                }
            }
        }
    }

    component PreviewIconButton: Item {
        property string glyph
        property color plateColor
        property color iconColor

        width: root._material ? root._plateSize : MatusConfig.dock.iconSize
        height: root._dockInnerH

        Behavior on width {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }

        Behavior on height {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }

        MaterialShape {
            opacity: root._material ? 1 : 0
            visible: opacity > 0
            anchors.centerIn: parent
            implicitSize: root._plateSize
            shape: MaterialShape.Shape.Cookie6Sided
            color: plateColor

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on implicitSize {
                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MatusIcon {
            anchors.centerIn: parent

            text: glyph
            font.pixelSize: root._iconPixel
            color: iconColor

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    component PreviewDivider: Item {
        width: 2
        height: root._dockInnerH

        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: MatusConfig.dock.iconSize * 0.6
            color: Theming.withAlpha(Theming.surfaceOn, 0.15)
        }
    }
}

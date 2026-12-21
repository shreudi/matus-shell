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
import qs.Modules.Drawers.Launcher.Components

// Interactive launcher look preview: live app-view + search field card with mode/style pickers.
MatusConnectedRect {
    id: root

    property var tone: null
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool _compact: QsWindow.window?.compactRows ?? false

    readonly property bool _simple: MatusConfig.launcher.style === "simple"
    readonly property bool _spotlight: MatusConfig.launcher.mode === "spotlight"
    property int _selectedIdx: 0

    readonly property var _apps: [
        {
            "name": "Firefox",
            "subtitle": "Web Browser",
            "icon": "public"
        },
        {
            "name": "Terminal",
            "subtitle": "Command line",
            "icon": "terminal"
        },
        {
            "name": "Files",
            "subtitle": "File Manager",
            "icon": "folder"
        }
    ]

    signal modeSelected(string mode)
    signal styleSelected(string style)

    Layout.fillWidth: true
    implicitHeight: root._compact ? Math.round(520 * Theming.paddingMultiplier) : Math.round(450 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "apps"
            title: "Launcher look"
            subtitle: (root._spotlight ? "Centered Spotlight" : "Merged with dock") + " · " + (root._simple ? "Simple Spotlight search with translucent highlight" : "Material search pill with connected result cards")
            tone: root.effTone
        }

        // Live launcher preview stage
        ClippingRectangle {
            id: stage

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root._compact ? Math.round(190 * Theming.paddingMultiplier) : Math.round(230 * Theming.paddingMultiplier)
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            // Launcher panel — fused into the bottom edge (Merge) or centered floating card (Spotlight)
            Item {
                id: launcherPanel

                readonly property real _fillet: Math.min(MatusConfig.dock.roundCornerRadius, Math.round(22 * Theming.radiusMultiplier))

                width: Math.min(stage.width - Math.round(48 * Theming.paddingMultiplier), Math.round(320 * Theming.paddingMultiplier))
                height: panelCol.implicitHeight + Math.round(18 * Theming.paddingMultiplier)
                x: (stage.width - width) / 2
                y: root._spotlight ? (stage.height - height) / 2 : (stage.height - height)

                Rectangle {
                    anchors.fill: parent
                    visible: root._spotlight
                    radius: Theming.radiusLg
                    color: Theming.surface

                    MatusShellShadow {
                        active: root._spotlight
                    }
                }

                MatusConcavedRect {
                    visible: !root._spotlight
                    x: -launcherPanel._fillet
                    width: parent.width + 2 * launcherPanel._fillet
                    height: parent.height
                    color: Theming.surface
                    bodyX: launcherPanel._fillet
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
                            "y": height - launcherPanel._fillet,
                            "size": launcherPanel._fillet,
                            "corner": MatusConcavedRect.CornerEnum.BottomRight
                        },
                        {
                            "x": launcherPanel._fillet + parent.width,
                            "y": height - launcherPanel._fillet,
                            "size": launcherPanel._fillet,
                            "corner": MatusConcavedRect.CornerEnum.BottomLeft
                        }
                    ]
                }

                ColumnLayout {
                    id: panelCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                    spacing: root._simple ? Math.round(6 * Theming.spacingMultiplier) : Math.round(8 * Theming.spacingMultiplier)

                    // Search bar preview
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root._simple ? Math.round(28 * Theming.paddingMultiplier) : Math.round(34 * Theming.paddingMultiplier)
                        radius: root._simple ? Math.round(8 * Theming.radiusMultiplier) : height / 2
                        color: root._simple ? "transparent" : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root._simple ? Math.round(4 * Theming.paddingMultiplier) : Math.round(6 * Theming.paddingMultiplier)
                            anchors.rightMargin: Math.round(4 * Theming.paddingMultiplier)
                            anchors.topMargin: root._simple ? 0 : Math.round(4 * Theming.paddingMultiplier)
                            anchors.bottomMargin: root._simple ? 0 : Math.round(4 * Theming.paddingMultiplier)
                            spacing: Math.round(6 * Theming.spacingMultiplier)

                            // Search icon — Cookie6Sided in Material, plain icon in Simple
                            Item {
                                Layout.preferredWidth: root._simple ? Math.round(18 * Theming.paddingMultiplier) : Math.round(22 * Theming.paddingMultiplier)
                                Layout.preferredHeight: Layout.preferredWidth
                                Layout.alignment: Qt.AlignVCenter

                                MaterialShape {
                                    anchors.fill: parent
                                    visible: !root._simple
                                    shape: MaterialShape.Shape.Cookie6Sided
                                    color: Theming.primaryContainer
                                }

                                MatusIcon {
                                    anchors.centerIn: parent
                                    text: "search"
                                    font.pixelSize: root._simple ? Math.round(15 * Theming.fontMultiplier) : Math.round(13 * Theming.fontMultiplier)
                                    color: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary) : Theming.primaryContainerOn
                                }
                            }

                            // Inner input pill (Material) or plain placeholder (Simple)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: height / 2
                                color: root._simple ? "transparent" : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

                                MatusText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: root._simple ? Math.round(2 * Theming.paddingMultiplier) : Math.round(10 * Theming.paddingMultiplier)
                                    text: "Search..."
                                    size: root._simple ? Math.round(12 * Theming.fontMultiplier) : Math.round(11 * Theming.fontMultiplier)
                                    weight: MatusText.Weight.Medium
                                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                }
                            }
                        }
                    }

                    // Hairline divider in Simple (Spotlight) style
                    MatusDivider {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        visible: root._simple
                    }

                    // Applications category header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(6 * Theming.paddingMultiplier)
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusIcon {
                            text: "apps"
                            font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        }

                        MatusText {
                            text: "Applications"
                            size: Math.round(10 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        }
                    }

                    // App list rows
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root._simple ? 0 : Math.round(2 * Theming.spacingMultiplier)

                        Repeater {
                            model: root._apps

                            delegate: Item {
                                id: appRow

                                required property int index
                                required property var modelData

                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(34 * Theming.paddingMultiplier)

                                LauncherRowBackground {
                                    id: appRowBg

                                    index: appRow.index
                                    currentIndex: root._selectedIdx
                                    hovered: rowMa.containsMouse
                                    groupFirst: appRow.index === 0
                                    groupLast: appRow.index === root._apps.length - 1
                                    maxRadius: Math.round(16 * Theming.radiusMultiplier)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
                                    anchors.rightMargin: Math.round(10 * Theming.paddingMultiplier)
                                    spacing: Math.round(8 * Theming.spacingMultiplier)

                                    MatusIcon {
                                        text: appRow.modelData.icon
                                        font.pixelSize: Math.round(15 * Theming.fontMultiplier)
                                        color: appRowBg.iconColor
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 0

                                        MatusText {
                                            text: appRow.modelData.name
                                            size: Math.round(11 * Theming.fontMultiplier)
                                            weight: MatusText.Weight.DemiBold
                                            color: appRowBg.primaryTextColor
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        MatusText {
                                            text: appRow.modelData.subtitle
                                            size: Math.round(9 * Theming.fontMultiplier)
                                            color: appRowBg.secondaryTextColor
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rowMa

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root._selectedIdx = appRow.index
                                }
                            }
                        }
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
                currentValue: MatusConfig.launcher.mode
                model: [
                    {
                        "label": "Merge",
                        "value": "merge",
                        "icon": "line_curve"
                    },
                    {
                        "label": "Spotlight",
                        "value": "spotlight",
                        "icon": "search"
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
                currentValue: MatusConfig.launcher.style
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
}

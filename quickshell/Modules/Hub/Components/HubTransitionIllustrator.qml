pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Transitions selector Expressive GridTiles.
MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color accColor: effTone.acc
    readonly property color accOnColor: effTone.accOn
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on
    readonly property bool parallaxActive: MatusConfig.wallpaper.parallaxEnabled

    // QML transition modes (used when parallax is active)
    readonly property var qmlModes: [
        {
            "label": "None",
            "value": "none",
            "desc": "Instant switch",
            "icon": "block",
            "restShape": MaterialShape.Shape.Cookie4Sided,
            "morphShape": MaterialShape.Shape.Cookie4Sided
        },
        {
            "label": "Fade",
            "value": "fade",
            "desc": "Smooth cross-fade",
            "icon": "opacity",
            "restShape": MaterialShape.Shape.Circle,
            "morphShape": MaterialShape.Shape.SoftBurst
        },
        {
            "label": "Zoom in",
            "value": "zoomIn",
            "desc": "Scale up into view",
            "icon": "zoom_in",
            "restShape": MaterialShape.Shape.Cookie9Sided,
            "morphShape": MaterialShape.Shape.Cookie12Sided
        },
        {
            "label": "Zoom out",
            "value": "zoomOut",
            "desc": "Scale down into view",
            "icon": "zoom_out",
            "restShape": MaterialShape.Shape.Cookie12Sided,
            "morphShape": MaterialShape.Shape.Cookie9Sided
        },
        {
            "label": "Random",
            "value": "random",
            "desc": "Random mixed effects",
            "icon": "shuffle",
            "restShape": MaterialShape.Shape.Cookie12Sided,
            "morphShape": MaterialShape.Shape.Sunny
        }
    ]

    // skwd transition families (used when parallax is off and skwd handles transitions)
    readonly property var skwdFamilies: {
        var cat = MatusWallpaperService.effectiveSkwdTransitions
        if (!cat || cat.length === 0)
            return []
        return cat.map(function (fam) {
            var iconName = "animation"
            var restShape = MaterialShape.Shape.Cookie9Sided
            var morphShape = MaterialShape.Shape.SoftBurst

            if (fam.key === "random") {
                iconName = "shuffle"
                restShape = MaterialShape.Shape.Cookie12Sided
                morphShape = MaterialShape.Shape.Sunny
            } else if (fam.key === "fade") {
                iconName = "opacity"
                restShape = MaterialShape.Shape.Circle
                morphShape = MaterialShape.Shape.SoftBurst
            } else if (fam.key === "circle") {
                iconName = "blur_circular"
                restShape = MaterialShape.Shape.Circle
                morphShape = MaterialShape.Shape.Cookie9Sided
            } else if (fam.key === "wipe") {
                iconName = "swipe"
                restShape = MaterialShape.Shape.Cookie4Sided
                morphShape = MaterialShape.Shape.Cookie6Sided
            } else if (fam.key === "dissolve") {
                iconName = "grain"
                restShape = MaterialShape.Shape.Cookie7Sided
                morphShape = MaterialShape.Shape.Cookie12Sided
            } else if (fam.key === "slide") {
                iconName = "compare_arrows"
                restShape = MaterialShape.Shape.Cookie6Sided
                morphShape = MaterialShape.Shape.Clover4Leaf
            } else if (fam.key === "warp") {
                iconName = "all_inclusive"
                restShape = MaterialShape.Shape.Cookie9Sided
                morphShape = MaterialShape.Shape.Bun
            } else if (fam.key === "break") {
                iconName = "grid_view"
                restShape = MaterialShape.Shape.Cookie4Sided
                morphShape = MaterialShape.Shape.SoftBurst
            } else if (fam.key === "sand") {
                iconName = "grain"
                restShape = MaterialShape.Shape.Cookie7Sided
                morphShape = MaterialShape.Shape.Clover8Leaf
            } else if (fam.key === "studio") {
                iconName = "movie"
                restShape = MaterialShape.Shape.Cookie6Sided
                morphShape = MaterialShape.Shape.Sunny
            }

            return {
                "label": fam.label || fam.key,
                "value": fam.key,
                "desc": fam.description || (fam.shaders ? (fam.shaders.length + " shaders") : ""),
                "icon": iconName,
                "restShape": restShape,
                "morphShape": morphShape
            }
        })
    }

    readonly property string currentSkwdShader: MatusConfig.wallpaper.skwdTransition || "random"
    readonly property string currentSkwdFamily: MatusWallpaperService.skwdFamilyFor(currentSkwdShader)
    readonly property var currentFamilyShaders: MatusWallpaperService.skwdShadersInFamily(currentSkwdFamily)

    implicitWidth: parent ? parent.width : 0
    implicitHeight: mainCol.implicitHeight + Math.round(36 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    ColumnLayout {
        id: mainCol

        anchors.fill: parent
        anchors.leftMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(16 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        // Header Status Title
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                iconName: "animation"
                iconSize: Math.round(16 * Theming.paddingMultiplier)
                padding: Math.round(7 * Theming.paddingMultiplier)
                leapOnHover: true
                restShape: MaterialShape.Shape.Cookie9Sided
                active: false
                inactiveContainerColor: Theming.withAlpha(root.accColor, 0.16)
                inactiveIconColor: root.accColor
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                MatusText {
                    text: root.parallaxActive ? "Quickshell Transitions" : "skwd-walld GPU Transitions"
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    color: root.textColor
                }

                MatusText {
                    text: root.parallaxActive ? "QML entrance transitions (handled by Quickshell while Parallax is active)" : "Hardware-accelerated shader transitions (handled by skwd-walld)"
                    size: Theming.fontSizeSmallest
                    weight: MatusText.Weight.Regular
                    color: root.textVariantColor
                    opacity: 0.80
                }
            }
        }

        // QML Transitions Grid (when Parallax is ON)
        HubOptionGrid {
            visible: root.parallaxActive
            Layout.fillWidth: true
            tone: root.effTone
            columns: 5
            tileHeight: Math.round(102 * Theming.paddingMultiplier)
            currentValue: MatusConfig.wallpaper.transition
            model: root.qmlModes
            useShapeIcon: true
            onSelected: val => {
                MatusConfig.wallpaper.transition = val
                MatusLogger.log("Set", "Wallpaper transition: " + val)
            }
        }

        // skwd GPU Transition Families Grid (when Parallax is OFF)
        HubOptionGrid {
            visible: !root.parallaxActive
            Layout.fillWidth: true
            tone: root.effTone
            columns: Math.min(4, Math.max(2, Math.floor(parent.width / Math.round(150 * Theming.paddingMultiplier))))
            tileHeight: Math.round(102 * Theming.paddingMultiplier)
            currentValue: root.currentSkwdFamily
            model: root.skwdFamilies
            useShapeIcon: true
            onSelected: val => {
                MatusWallpaperService.setSkwdFamily(val)
                MatusLogger.log("Set", "skwd transition family: " + val)
            }
        }

        // Sub-shader Variant Chips (when an skwd family with multiple shaders is chosen)
        ColumnLayout {
            visible: !root.parallaxActive && root.currentSkwdFamily !== "random" && root.currentFamilyShaders && root.currentFamilyShaders.length > 1
            Layout.fillWidth: true
            Layout.topMargin: Math.round(6 * Theming.spacingMultiplier)
            spacing: Math.round(8 * Theming.spacingMultiplier)

            MatusText {
                text: "Shader Preset in " + (MatusWallpaperService.skwdFamilyItem(root.currentSkwdFamily)?.label || root.currentSkwdFamily)
                size: Theming.fontSizeSmallest
                weight: MatusText.Weight.Medium
                color: root.textVariantColor
            }

            Flow {
                Layout.fillWidth: true
                spacing: Math.round(6 * Theming.spacingMultiplier)

                Repeater {
                    model: root.currentFamilyShaders

                    MatusButton {
                        required property var modelData

                        text: modelData.text
                        size: MatusButton.Size.XS
                        tone: root.effTone
                        active: root.currentSkwdShader === modelData.value
                        onClicked: {
                            MatusConfig.wallpaper.skwdTransition = modelData.value
                            MatusLogger.log("Set", "skwd wallpaper transition shader: " + modelData.value)
                        }
                    }
                }
            }
        }
    }
}

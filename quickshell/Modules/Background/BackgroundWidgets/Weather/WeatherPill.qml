pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// M3 Expressive weather pill widget (Material, Wallpaper, Blur)
BackgroundWidgetRoot {
    id: root

    readonly property var cfg: MatusConfig.backgroundWidgets.weather.pill

    style: root.cfg.style || "material"
    styleConfig: root.cfg
    backgroundColorRole: root.cfg.backgroundColor
    widgetScale: MatusConfig.backgroundWidgets.weather.pill.scale ?? 1.0

    implicitWidth: 240
    implicitHeight: 240
    width: implicitWidth
    height: implicitHeight

    // Unclipped drop shadow behind pill silhouette
    BackgroundWidgetShapeShadow {
        anchors.fill: parent
        z: -1
        active: root.showShadows
        shape: MaterialShape.Shape.Pill
        shadowColor: root.shadowColor
        shadowOpacity: root.shadowOpacity
        shadowBlurMax: Math.round(root.shadowBlur)
        shadowBlur: root.shadowBlurNormalized
        shadowOffsetY: root.shadowOffsetY
    }

    // Lazy-loaded style backdrops so Material allocates zero mask/blur FBOs
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : (root.isLiquid ? liquidBackdrop : (root.isWallpaper ? wallpaperBackdrop : null)))
    }

    // Outer pill border overlay
    MaterialShapeBorder {
        anchors.fill: parent
        shape: MaterialShape.Shape.Pill
        borderWidth: root.outerBorderWidth
        borderColor: root.cardBorderColor
        visible: root.outerBorderWidth > 0
    }

    // 1. Solid Material Pill
    Component {
        id: materialBackdrop

        MaterialShape {
            shape: MaterialShape.Shape.Pill
            color: root.bgColor
        }
    }

    // 2. Liquid Frosted Bokeh Blur Backdrop (masked to Material Pill shape)
    Component {
        id: blurBackdrop

        Item {
            PillShapeMask {
                id: pillShapeMask
            }

            MaskedPillSurface {
                mask: pillShapeMask

                MatusDitherBlur {
                    anchors.fill: parent
                    cornerRadius: 0
                    canvasX: root.visualCanvasX
                    canvasY: root.visualCanvasY
                    screenWidth: root.screenWidth
                    screenHeight: root.screenHeight
                    visualScale: root.effectiveScale
                }
            }
        }
    }

    // 2b. Liquid Glass Backdrop (masked to Material Pill shape, rim disabled)
    Component {
        id: liquidBackdrop

        Item {
            PillShapeMask {
                id: pillShapeMask
            }

            MaskedPillSurface {
                mask: pillShapeMask

                BackgroundWidgetLiquidGlass {
                    readonly property real _scaleFactor: Math.max(0.01, root.effectiveScale)

                    anchors.fill: parent
                    widgetRoot: root
                    rimEnabled: false
                    radius: 0
                    screenX: root.visualCanvasX / _scaleFactor
                    screenY: root.visualCanvasY / _scaleFactor
                    screenWidth: root.screenWidth / _scaleFactor
                    screenHeight: root.screenHeight / _scaleFactor
                }
            }
        }
    }

    // 3. Ambient Wallpaper Backdrop Container (masked to Material Pill shape)
    Component {
        id: wallpaperBackdrop

        Item {
            PillShapeMask {
                id: pillShapeMask
            }

            MaskedPillSurface {
                mask: pillShapeMask

                // Ambient blurred wallpaper image source
                Image {
                    id: bgSource

                    anchors.fill: parent
                    source: root.wallpaperSource
                    sourceSize: Qt.size(480, 480)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    visible: false
                }

                // MultiEffect GPU ambient blur layer
                MultiEffect {
                    anchors.fill: parent
                    source: bgSource
                    blurEnabled: true
                    blur: 1.0
                    saturation: 0.25
                    brightness: -0.20
                    visible: root.wallpaperSource !== ""
                    opacity: 0.65
                }

                // Ambient surface tint
                Rectangle {
                    anchors.fill: parent
                    color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
                }

                // Subtle glare specular gradient overlay
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.isDark ? 0.10 : 0.20)
                        }
                        GradientStop {
                            position: 0.40
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.isDark ? 0.02 : 0.06)
                        }
                        GradientStop {
                            position: 1.0
                            color: "transparent"
                        }
                    }
                }
            }
        }
    }

    // Temperature text (top-right)
    MatusText {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 36
        anchors.topMargin: 42
        text: MatusWeatherService.temperature.replace("°C", "°").replace("°F", "°")
        color: root.accentColor
        size: 76
        axes: ({
                "wght": 700,
                "wdth": 100
            })
        z: 1
    }

    // Condition icon — Cookie9 disc, bottom-left
    MaterialShape {
        width: 100
        height: 100

        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 24
        }

        shape: MaterialShape.Shape.Cookie9Sided
        color: root.accentColor

        MatusIcon {
            anchors.centerIn: parent
            text: MatusWeatherService.iconName
            fill: 1
            color: root.accentColorOn
            font.pixelSize: 50
        }
    }

    // Invisible pill texture feeding the backdrop mask
    component PillShapeMask: MaterialShape {
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * root.renderScale), Math.round(height * root.renderScale))
        shape: MaterialShape.Shape.Pill
        color: "black"
    }

    // Backdrop surface clipped to the pill silhouette
    component MaskedPillSurface: Item {
        id: surface

        property Item mask

        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * root.renderScale), Math.round(height * root.renderScale))
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: surface.mask
            maskSpreadAtMin: 1
            maskThresholdMin: 0.5
        }
    }
}

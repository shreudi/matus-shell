pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Components.Visual

// Shared paint-only backdrop for styleable background widgets (material, wallpaper, blur, liquid)
Item {
    id: root

    required property BackgroundWidgetRoot widgetRoot
    property real radius: 26
    property color materialColor: root.widgetRoot.bgColor
    property string wallpaperSource: root.widgetRoot.wallpaperSource
    // Shared key (url + 480x240) across wallpaper-style widgets and CookieClock
    property bool cacheWallpaper: true
    property real borderWidth: root.widgetRoot.outerBorderWidth
    property color borderColor: root.widgetRoot.cardBorderColor
    property real canvasOffsetX: 0
    property real canvasOffsetY: 0

    BackgroundWidgetShadow {
        radius: root.radius
    }

    Loader {
        anchors.fill: parent
        active: root.visible
        sourceComponent: root.widgetRoot.isMaterial ? materialBackdrop : (root.widgetRoot.isLiquid ? liquidBackdrop : (root.widgetRoot.isBlur ? blurBackdrop : (root.widgetRoot.isWallpaper ? wallpaperBackdrop : null)))
    }

    // Liquid Glass: refracted pre-blurred wallpaper + specular rim (no flat Material border)
    Component {
        id: liquidBackdrop

        BackgroundWidgetLiquidGlass {
            anchors.fill: parent
            widgetRoot: root.widgetRoot
            radius: root.radius
            screenX: root.widgetRoot.visualCanvasX + root.canvasOffsetX * root.widgetRoot.effectiveScale
            screenY: root.widgetRoot.visualCanvasY + root.canvasOffsetY * root.widgetRoot.effectiveScale
            screenWidth: root.widgetRoot.screenWidth
            screenHeight: root.widgetRoot.screenHeight
        }
    }

    // Material: flat M3 surface with zero blur/clipping FBOs
    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: root.materialColor
            border.width: root.borderWidth
            border.color: root.borderColor
        }
    }

    // Blur: live wallpaper bokeh dither blur + optional global border
    Component {
        id: blurBackdrop

        Item {
            anchors.fill: parent

            MatusDitherBlur {
                anchors.fill: parent
                cornerRadius: root.radius
                canvasX: root.widgetRoot.visualCanvasX + root.canvasOffsetX * root.widgetRoot.effectiveScale
                canvasY: root.widgetRoot.visualCanvasY + root.canvasOffsetY * root.widgetRoot.effectiveScale
                screenWidth: root.widgetRoot.screenWidth
                screenHeight: root.widgetRoot.screenHeight
                visualScale: root.widgetRoot.effectiveScale
            }

            Rectangle {
                anchors.fill: parent
                radius: root.radius
                color: "transparent"
                border.width: root.borderWidth
                border.color: root.borderColor
                visible: root.borderWidth > 0
            }
        }
    }

    // Wallpaper: ambient blurred wallpaper + dark surface tint + subtle glare specular
    Component {
        id: wallpaperBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.radius
            color: Theming.surfaceContainer

            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(480, 240)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: root.cacheWallpaper
                visible: false
            }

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

            Rectangle {
                anchors.fill: parent
                color: Theming.withAlpha(Theming.surface, 0.58)
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha(Theming.surfaceOn, 0.06)
                    }
                    GradientStop {
                        position: 0.4
                        color: "transparent"
                    }
                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha(Theming.shadow, 0.14)
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: root.radius
                color: "transparent"
                border.width: root.borderWidth
                border.color: root.borderColor
                visible: root.borderWidth > 0
            }
        }
    }
}

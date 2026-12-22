pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Components.Visual

// Shared paint-only backdrop for styleable background widgets (material, wallpaper, blur)
Item {
    id: root

    required property BackgroundWidgetRoot widgetRoot
    property real radius: 26
    property color materialColor: root.widgetRoot.bgColor
    property string wallpaperSource: root.widgetRoot.wallpaperSource
    property bool cacheWallpaper: true
    property real borderWidth: root.widgetRoot.cardBorderWidth
    property color borderColor: root.widgetRoot.cardBorderColor
    property real canvasOffsetX: 0
    property real canvasOffsetY: 0

    readonly property bool _isMaterial: root.widgetRoot.isMaterial
    readonly property bool _isBlur: root.widgetRoot.isBlur
    readonly property bool _isWallpaper: root.widgetRoot.isWallpaper

    Loader {
        anchors.fill: parent
        active: root.visible
        sourceComponent: root._isMaterial ? materialBackdrop : (root._isBlur ? blurBackdrop : (root._isWallpaper ? wallpaperBackdrop : null))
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

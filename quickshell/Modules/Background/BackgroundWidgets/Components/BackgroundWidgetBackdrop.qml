pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Core
import qs.Components.Visual

// Shared paint-only backdrop for styleable background widgets (material, wallpaper, blur)
Item {
    id: root

    required property var widgetRoot
    property real radius: 26
    property color materialColor: root.widgetRoot ? root.widgetRoot.bgColor : Theming.primaryContainer
    property string wallpaperSource: root.widgetRoot ? root.widgetRoot.wallpaperSource : ""
    property real borderWidth: root.widgetRoot ? root.widgetRoot.cardBorderWidth : 0
    property color borderColor: root.widgetRoot ? root.widgetRoot.cardBorderColor : "transparent"
    property real canvasOffsetX: 0
    property real canvasOffsetY: 0

    readonly property bool _isMaterial: root.widgetRoot ? root.widgetRoot.isMaterial : true
    readonly property bool _isBlur: root.widgetRoot ? root.widgetRoot.isBlur : false
    readonly property bool _isWallpaper: root.widgetRoot ? root.widgetRoot.isWallpaper : false

    Loader {
        anchors.fill: parent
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
                canvasX: root.widgetRoot ? (root.widgetRoot.visualCanvasX + root.canvasOffsetX * root.widgetRoot.effectiveScale) : 0
                canvasY: root.widgetRoot ? (root.widgetRoot.visualCanvasY + root.canvasOffsetY * root.widgetRoot.effectiveScale) : 0
                screenWidth: root.widgetRoot ? root.widgetRoot.screenWidth : 1920
                screenHeight: root.widgetRoot ? root.widgetRoot.screenHeight : 1080
                visualScale: root.widgetRoot ? root.widgetRoot.effectiveScale : 1.0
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
                cache: true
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

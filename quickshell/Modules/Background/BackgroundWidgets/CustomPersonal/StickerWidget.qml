pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Sticker widget
BackgroundWidgetRoot {
    id: root

    property string imagePath: ""
    property real widgetSize: 200
    property int outlineWidth: 0
    property string glowColor: "white"
    property real tilt: 0
    property real widgetOpacity: 1.0
    property bool editMode: false

    readonly property bool _hasImage: root.imagePath !== ""
    readonly property url _resolvedSource: {
        if (!root._hasImage)
            return ""
        return root.imagePath.startsWith("/") ? "file://" + root.imagePath : root.imagePath
    }
    // Literal glow choices from the Hub (black / white / primary)
    readonly property color _resolvedGlowColor: {
        switch (root.glowColor) {
        case "black":
            return Theming.scrim
        case "primary":
            return Theming.primary
        default:
            return "white"
        }
    }

    signal pathDropped(string cleanPath)

    popAnimEnabled: false
    implicitWidth: root.widgetSize
    implicitHeight: root.widgetSize
    width: implicitWidth
    height: implicitHeight

    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale
        opacity: root.widgetOpacity
        rotation: root.tilt

        Behavior on rotation {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Image {
            id: stickerImage

            anchors.fill: parent
            source: root._resolvedSource
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
            smooth: true
            mipmap: true
            // MatusSupersampled already scales width/height by renderScale
            sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
            visible: root._hasImage

            // Only allocate FBO + run shadow shader when an image is present and outline glow is non-zero
            layer.enabled: root._hasImage && root.outlineWidth > 0
            layer.smooth: true
            layer.textureSize: Qt.size(Math.round(width), Math.round(height))

            layer.effect: MultiEffect {
                shadowEnabled: true
                // Tighter blurMax proportional to outlineWidth avoids oversized shader kernels
                blurMax: Math.max(8, Math.min(64, Math.ceil(root.outlineWidth * root.renderScale * 1.5)))
                shadowBlur: Math.min(1.0, (root.outlineWidth * root.renderScale) / blurMax)
                shadowColor: root._resolvedGlowColor
                shadowOpacity: 1.0
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }
    }

    // Placeholder container (matches the custom-image placeholder)
    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theming.primaryContainer
        visible: !root._hasImage

        ImageDropPlaceholder {
            anchors.fill: parent
            hasImage: root._hasImage
            editMode: root.editMode
            acceptedExtensions: ["png", "svg", "webp", "gif"]
            onPathDropped: cleanPath => root.pathDropped(cleanPath)
        }
    }
}

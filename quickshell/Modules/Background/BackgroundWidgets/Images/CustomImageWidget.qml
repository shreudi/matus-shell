pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

BackgroundWidgetRoot {
    id: root

    property string imagePath: ""
    property real widgetSize: 200
    property string shapeName: "Rounded"
    property int cornerRadius: 24
    property bool editMode: false

    readonly property bool _isRounded: root.shapeName === "Rounded"
    readonly property bool _hasImage: root.imagePath !== ""
    readonly property url _resolvedSource: {
        if (!root._hasImage)
            return ""
        return root.imagePath.startsWith("/") ? "file://" + root.imagePath : root.imagePath
    }

    signal pathDropped(string cleanPath)

    popAnimEnabled: false
    implicitWidth: root.widgetSize
    implicitHeight: root.widgetSize
    width: implicitWidth
    height: implicitHeight

    // Rounded mode drop shadow (zero-FBO analytical shadow, unclipped)
    BackgroundWidgetShadow {
        active: root._isRounded
        radius: root.cornerRadius
    }

    // Custom M3 shape drop shadow (padded, unclipped)
    BackgroundWidgetShapeShadow {
        anchors.fill: parent
        z: -1
        active: root.showShadows && !root._isRounded
        shapeString: root.shapeName
        shadowColor: root.shadowColor
        shadowOpacity: root.shadowOpacity
        shadowBlurMax: Math.round(root.shadowBlur)
        shadowBlur: root.shadowBlurNormalized
        shadowOffsetY: root.shadowOffsetY
    }

    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            anchors.fill: parent

            // Rounded Mode
            ClippingRectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: !root._hasImage ? Theming.primaryContainer : "transparent"
                visible: root._isRounded

                Image {
                    anchors.fill: parent
                    source: root._isRounded ? root._resolvedSource : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    mipmap: true
                    // MatusSupersampled already scales width/height by renderScale
                    sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                    visible: root._hasImage
                }
            }

            // Custom M3 Shape (Empty State)
            MaterialShape {
                anchors.fill: parent
                shapeString: root.shapeName
                color: Theming.primaryContainer
                visible: !root._isRounded && !root._hasImage
            }

            // Custom M3 Shape (With image)
            Loader {
                anchors.fill: parent
                active: !root._isRounded && root._hasImage

                sourceComponent: Component {
                    ClippingMaterialShape {
                        shape: root.shapeName
                        color: Theming.primaryContainer

                        Image {
                            anchors.fill: parent
                            source: root._resolvedSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            smooth: true
                            mipmap: true
                            sourceSize: Qt.size(Math.ceil(Math.max(1, width)), Math.ceil(Math.max(1, height)))
                        }
                    }
                }
            }

            // Rounded Mode border overlay
            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: "transparent"
                border.width: root.outerBorderWidth * root.renderScale
                border.color: root.cardBorderColor
                visible: root._isRounded && root.outerBorderWidth > 0
            }

            // Custom M3 Shape Mode border overlay
            MaterialShapeBorder {
                anchors.fill: parent
                shapeString: root.shapeName
                borderWidth: root.outerBorderWidth * root.renderScale
                borderColor: root.cardBorderColor
                visible: !root._isRounded && root.outerBorderWidth > 0
            }
        }
    }

    ImageDropPlaceholder {
        anchors.fill: parent
        hasImage: root._hasImage
        editMode: root.editMode
        acceptedExtensions: ["png", "jpg", "jpeg", "webp", "avif", "bmp", "gif", "tiff", "tif"]
        onPathDropped: cleanPath => root.pathDropped(cleanPath)
    }
}

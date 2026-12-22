pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Media player settings — shared preset/background for every size variant.
HubPageBase {
    id: root

    readonly property var _backgroundModel: [
        {
            "text": "Album Art",
            "icon": "image",
            "value": "art"
        },
        {
            "text": "Wallpaper",
            "icon": "wallpaper",
            "value": "wallpaper"
        }
    ]

    readonly property var _styleModel: [
        {
            "text": "Wallpaper",
            "value": "wallpaper"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    readonly property bool _isWallpaper: (MatusConfig.backgroundWidgets.media.style || "material") === "wallpaper"
    readonly property string _currentShape: MatusConfig.backgroundWidgets.media.shape.shape || "Cookie9Sided"
    readonly property var _shapeModel: MatusWidgetRegistry.imageShapes.filter(s => s.value !== "Rounded")

    function _shapeModelFor(shape) {
        var s = shape || "Cookie9Sided"
        for (var i = 0; i < root._shapeModel.length; i++) {
            if (root._shapeModel[i].value === s)
                return root._shapeModel
        }
        return root._shapeModel.concat([
            {
                "value": s,
                "text": s + " (legacy)"
            }
        ])
    }

    function _shapeTextFor(shape) {
        var model = root._shapeModelFor(shape)
        var s = shape || "Cookie9Sided"
        for (var i = 0; i < model.length; i++) {
            if (model[i].value === s)
                return model[i].text
        }
        return model.length > 0 ? model[0].text : s
    }

    function _styleIndex() {
        var s = MatusConfig.backgroundWidgets.media.style || "material"
        for (let i = 0; i < _styleModel.length; i++) {
            if (_styleModel[i].value === s)
                return i
        }
        return 1
    }

    function _backgroundIndex() {
        var mode = MatusConfig.backgroundWidgets.media.backgroundMode || "art"
        for (let i = 0; i < _backgroundModel.length; i++) {
            if (_backgroundModel[i].value === mode)
                return i
        }
        return 0
    }

    title: "Media Player Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Media Player"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "category"
        title: "Preset"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._styleModel
                currentIndex: root._styleIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.media.style = root._styleModel[index].value
                    MatusLogger.log("Set", "Media preset: " + root._styleModel[index].value)
                }
            }
        ]
    }

    MatusConnectedRow {
        visible: root._isWallpaper
        interactive: false
        iconName: "wallpaper"
        title: "Background"
        subtitle: "Blur album art thumbnail or desktop wallpaper"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backgroundModel
                currentIndex: root._backgroundIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.media.backgroundMode = root._backgroundModel[index].value
                    MatusLogger.log("Set", "Media background: " + root._backgroundModel[index].value)
                }
            }
        ]
    }

    HubSectionHeader {
        text: "Shape Widget"
    }

    // Shape picker grid (matches ImagesSettings)
    MatusConnectedRect {
        id: shapeSegment

        Layout.fillWidth: true
        first: true
        last: true
        implicitHeight: shapeCol.implicitHeight + Math.round(24 * Theming.paddingMultiplier)

        ColumnLayout {
            id: shapeCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            RowLayout {
                Layout.fillWidth: true

                MatusIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: "shapes"
                    color: shapeSegment.effTone ? shapeSegment.effTone.acc : Theming.primary
                    font.pixelSize: Theming.iconSizeSm
                }

                MatusText {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Shape"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: shapeSegment.effTone ? shapeSegment.effTone.on : Theming.surfaceOn
                }

                Item {
                    Layout.fillWidth: true
                }

                MatusText {
                    Layout.alignment: Qt.AlignVCenter
                    text: root._shapeTextFor(root._currentShape)
                    size: Theming.fontSizeSmall
                    color: shapeSegment.effTone ? Theming.withAlpha(shapeSegment.effTone.on, Theming.opacityHint) : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 6
                columnSpacing: Math.round(6 * Theming.paddingMultiplier)
                rowSpacing: Math.round(6 * Theming.paddingMultiplier)

                Repeater {
                    model: root._shapeModelFor(root._currentShape)

                    delegate: Item {
                        id: shapeTile

                        required property var modelData
                        required property int index

                        readonly property bool _selected: shapeTile.modelData.value === root._currentShape
                        readonly property color _tileBg: shapeTile._selected ? (shapeSegment.effTone ? shapeSegment.effTone.acc : Theming.primary) : (shapeSegment.effTone ? shapeSegment.effTone.well : Theming.surfaceContainerHigh)
                        readonly property color _tileFg: shapeTile._selected ? (shapeSegment.effTone ? shapeSegment.effTone.accOn : Theming.primaryOn) : (shapeSegment.effTone ? shapeSegment.effTone.on : Theming.surfaceOn)

                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(56 * Theming.paddingMultiplier)

                        Rectangle {
                            anchors.fill: parent
                            radius: Theming.radiusSm
                            color: shapeTile._tileBg
                        }

                        MaterialShape {
                            anchors.centerIn: parent
                            width: Math.round(38 * Theming.paddingMultiplier)
                            height: width
                            shapeString: shapeTile.modelData.value
                            color: shapeTile._tileFg
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theming.radiusSm
                            color: tileArea.containsMouse ? Theming.withAlpha(shapeTile._tileFg, Theming.opacityHover) : "transparent"
                        }

                        MatusIcon {
                            visible: shapeTile._selected
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: Math.round(4 * Theming.paddingMultiplier)
                            text: "check"
                            font.pixelSize: Theming.iconSizeSm
                            color: shapeTile._tileFg
                        }

                        MouseArea {
                            id: tileArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                MatusConfig.backgroundWidgets.media.shape.shape = shapeTile.modelData.value
                                MatusLogger.log("Set", "Media shape: " + shapeTile.modelData.value)
                            }
                        }
                    }
                }
            }
        }
    }
}

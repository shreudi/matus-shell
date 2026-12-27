pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// GridTile option picker with header and icon badges
ColumnLayout {
    id: root

    property var tone: null
    property string iconName: ""
    property string title: ""
    property string subtitle: ""
    property string rightText: ""
    property var model: []
    property string currentValue: ""
    property int columns: 5
    property real tileHeight: Math.round(90 * Theming.paddingMultiplier)
    property bool interactive: true
    property bool useShapeIcon: false
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property bool showReset: false
    property bool isModified: false
    property int headerRestShape: MaterialShape.Shape.Cookie9Sided
    property int headerMorphShape: MaterialShape.Shape.SoftBurst

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color accColor: effTone.acc
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on

    signal selected(string value)
    signal resetClicked

    spacing: Math.round(10 * Theming.spacingMultiplier)

    // Header Row (Optional: rendered only if title, icon, or rightText is provided)
    RowLayout {
        visible: root.title !== "" || root.iconName !== "" || root.rightText !== ""
        Layout.fillWidth: true
        spacing: Math.round(8 * Theming.spacingMultiplier)

        MaterialShapeIcon {
            visible: root.iconName !== ""
            iconName: root.iconName
            iconSize: Math.round(16 * Theming.fontMultiplier)
            padding: Math.round(7 * Theming.paddingMultiplier)
            leapOnHover: true
            restShape: root.headerRestShape
            morphShape: root.headerMorphShape
            active: false
            inactiveContainerColor: Theming.withAlpha(root.accColor, 0.16)
            inactiveIconColor: root.accColor
            Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
            visible: root.title !== ""
            Layout.fillWidth: root.rightText === "" && !root.showReset
            spacing: Theming.spacingXs

            MatusText {
                text: root.title
                size: root.subtitle !== "" ? Theming.fontSizeNormal : Theming.fontSizeSmall
                weight: MatusText.Weight.DemiBold
                color: root.textColor
            }

            MatusText {
                visible: root.subtitle !== ""
                text: root.subtitle
                size: Theming.fontSizeSmaller
                weight: MatusText.Weight.Regular
                color: root.textVariantColor
                opacity: 0.80
            }
        }

        Item {
            visible: root.rightText !== "" || root.showReset
            Layout.fillWidth: true
        }

        MatusText {
            visible: root.rightText !== ""
            text: root.rightText
            size: Theming.fontSizeSmaller
            weight: MatusText.Weight.Regular
            color: root.textVariantColor
            opacity: 0.80
        }

        MatusResetButton {
            visible: root.showReset
            tone: root.effTone
            isModified: root.isModified
            Layout.alignment: Qt.AlignVCenter
            onClicked: root.resetClicked()
        }
    }

    // Grid of Tiles with Top and Bottom Padding
    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: Math.round(6 * Theming.spacingMultiplier)
        Layout.bottomMargin: Math.round(6 * Theming.spacingMultiplier)
        columns: root.columns
        columnSpacing: Math.round(10 * Theming.spacingMultiplier)
        rowSpacing: Math.round(10 * Theming.spacingMultiplier)

        Repeater {
            model: root.model

            GridTile {
                id: tile

                required property var modelData
                readonly property bool itemDisabled: modelData.disabled === true

                Layout.fillWidth: true
                Layout.preferredHeight: root.tileHeight
                tone: root.effTone
                active: root.currentValue === modelData.value
                customActiveColor: root.accColor
                enabled: !tile.itemDisabled
                clickEnabled: root.interactive && !tile.itemDisabled
                opacity: tile.itemDisabled ? Theming.opacityDisabled : 1.0
                nudgeOnHover: root.nudgeOnHover
                hoverScale: root.hoverScale
                pressScale: root.pressScale
                onClicked: {
                    if (root.interactive && !tile.itemDisabled)
                        root.selected(modelData.value)
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                    spacing: Math.round(4 * Theming.spacingMultiplier)

                    MaterialShapeIcon {
                        visible: root.useShapeIcon
                        iconName: tile.modelData.icon || "animation"
                        iconSize: Math.round(15 * Theming.fontMultiplier)
                        padding: Math.round(7 * Theming.paddingMultiplier)
                        active: tile.active
                        leapOnActive: true
                        leapOnHover: true
                        restShape: tile.modelData.restShape !== undefined ? tile.modelData.restShape : MaterialShape.Shape.Cookie9Sided
                        morphShape: tile.modelData.morphShape !== undefined ? tile.modelData.morphShape : MaterialShape.Shape.SoftBurst
                        activeContainerColor: root.effTone.accOn
                        activeIconColor: root.accColor
                        inactiveContainerColor: Theming.withAlpha(root.accColor, 0.18)
                        inactiveIconColor: root.effTone.acc
                    }

                    Rectangle {
                        visible: !root.useShapeIcon
                        width: Math.round(28 * Theming.paddingMultiplier)
                        height: width
                        radius: Math.round(8 * Theming.radiusMultiplier)
                        color: tile.active ? root.effTone.accOn : Theming.withAlpha(root.accColor, 0.18)

                        MatusIcon {
                            anchors.centerIn: parent
                            text: tile.modelData.icon || "animation"
                            font.pixelSize: Math.round(16 * Theming.fontMultiplier)
                            color: tile.active ? root.accColor : root.effTone.acc
                        }
                    }

                    Item {
                        Layout.fillHeight: true
                    }

                    MatusText {
                        text: tile.modelData.label || ""
                        size: Theming.fontSizeSmall
                        weight: tile.active ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                        color: tile.active ? root.effTone.accOn : root.textColor
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    MatusText {
                        visible: (tile.modelData.desc || "") !== ""
                        text: tile.modelData.desc || ""
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Regular
                        color: tile.active ? root.effTone.accOn : root.textVariantColor
                        opacity: 0.80
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

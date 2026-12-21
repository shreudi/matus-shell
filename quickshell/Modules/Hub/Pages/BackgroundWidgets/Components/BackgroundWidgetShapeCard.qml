pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Shared material-shape catalog card for adding custom image shapes
Rectangle {
    id: card

    property string shapeValue: ""
    property string shapeText: ""
    property int count: 0
    property var catalog: null
    property bool previewsLive: false
    property var tone: null
    // Entrance cascade scalar (drawer page transitions); 1 = settled
    property real cascadeT: 1.0
    // Hover/press nudge, settled cards only (animated via _hoverFactor under cascadeT)
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real _hoverFactor: 1.0

    readonly property bool _settled: card.cascadeT > 0.99
    readonly property var effTone: card.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _cardColor: card.effTone ? card.effTone.row : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    readonly property color _wellColor: card.effTone ? card.effTone.well : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
    readonly property color _textColor: card.effTone ? card.effTone.on : Theming.surfaceOn
    readonly property color _textVariantColor: card.effTone ? card.effTone.onVariant : Theming.surfaceVariantOn
    readonly property color _hoverColor: card.effTone ? card.effTone.on : Theming.surfaceOn

    signal addRequested
    signal settingsRequested

    function _syncHoverFactor() {
        _hoverFactor = card._settled ? (cardArea.containsPress ? pressScale : cardArea.containsMouse ? hoverScale : 1.0) : 1.0
    }

    Layout.fillWidth: true
    implicitHeight: Math.round(182 * Theming.paddingMultiplier)
    radius: Math.round(26 * Theming.radiusMultiplier)
    color: card._cardColor
    opacity: card.cascadeT
    scale: card.cascadeT * card._hoverFactor
    z: cardArea.containsMouse ? 2 : 0
    transform: Translate {
        y: (1.0 - card.cascadeT) * Math.round(17 * Theming.paddingMultiplier)
    }

    on_SettledChanged: card._syncHoverFactor()

    Behavior on _hoverFactor {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Connections {
        function onContainsMouseChanged() {
            card._syncHoverFactor()
        }

        function onContainsPressChanged() {
            card._syncHoverFactor()
        }

        target: cardArea
    }

    // Rounded clipping for the hover layer and preview well (plain clip ignores radius)
    ClippingRectangle {
        anchors.fill: parent
        radius: card.radius
        color: "transparent"

        // Click surface under the tune button; pins a new image in this shape
        MouseArea {
            id: cardArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                MatusSoundService.playUi("widget-select")
                card.addRequested()
            }
        }

        // Hover state layer
        Rectangle {
            anchors.fill: parent
            color: cardArea.containsMouse ? Theming.withAlpha(card._hoverColor, Theming.opacityHover) : "transparent"
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Shape silhouette well
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(128 * Theming.paddingMultiplier)
                color: card._wellColor

                BackgroundWidgetPreview {
                    anchors.fill: parent
                    anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                    catalog: card.catalog
                    shapeName: card.shapeValue
                    previewActive: card.previewsLive
                }
            }

            // Name, pinned count and tune button
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(54 * Theming.paddingMultiplier)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
                    anchors.rightMargin: Math.round(8 * Theming.paddingMultiplier)
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.round(1 * Theming.spacingMultiplier)

                        MatusText {
                            Layout.fillWidth: true
                            text: card.shapeText
                            size: Theming.fontSizeNormal
                            weight: MatusText.Weight.Medium
                            color: card._textColor
                            elide: Text.ElideRight
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: card.count > 0 ? (card.count + " pinned") : "Tap to add"
                            size: Theming.fontSizeSmaller
                            color: card._textVariantColor
                            elide: Text.ElideRight
                        }
                    }

                    MatusIconButton {
                        Layout.alignment: Qt.AlignVCenter
                        iconName: "tune"
                        buttonSize: Theming.iconCircleSize
                        iconSize: Theming.iconSizeSm
                        bgColor: card.count > 0 ? (card.effTone ? card.effTone.acc : Theming.primary) : (card.effTone ? card.effTone.pill : Theming.surfaceContainerHighest)
                        iconColor: card.count > 0 ? (card.effTone ? card.effTone.accOn : Theming.primaryOn) : (card.effTone ? card.effTone.on : Theming.surfaceOn)
                        restShape: MaterialShape.Shape.Circle
                        morphShape: MaterialShape.Shape.Cookie9Sided
                        onClicked: card.settingsRequested()
                    }
                }
            }
        }
    }
}

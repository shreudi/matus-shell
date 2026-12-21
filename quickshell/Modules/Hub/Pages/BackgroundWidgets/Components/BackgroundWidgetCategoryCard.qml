pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Shared category card with label and live representative preview
Rectangle {
    id: card

    property string categoryName: ""
    property int itemCount: 0
    property var representativeEntry: null
    property string shapeName: ""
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
    readonly property color _textColor: card.effTone ? card.effTone.on : Theming.surfaceOn
    readonly property color _textVariantColor: card.effTone ? card.effTone.onVariant : Theming.surfaceVariantOn
    readonly property color _hoverColor: card.effTone ? card.effTone.on : Theming.surfaceOn

    signal activated

    function _syncHoverFactor() {
        _hoverFactor = card._settled ? (cardArea.containsPress ? pressScale : cardArea.containsMouse ? hoverScale : 1.0) : 1.0
    }

    Layout.fillWidth: true
    implicitHeight: Math.round(148 * Theming.paddingMultiplier)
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

    // Rounded clipping for the preview (plain clip ignores radius)
    ClippingRectangle {
        anchors.fill: parent
        radius: card.radius
        color: "transparent"

        // Live representative preview, fitted inside the right edge
        BackgroundWidgetPreview {
            anchors.right: parent.right
            anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Math.round(parent.width * 0.58), Math.round(parent.height * 1.7))
            height: parent.height - Math.round(24 * Theming.paddingMultiplier)
            catalog: card.catalog
            entry: card.representativeEntry
            shapeName: card.shapeName
            previewActive: card.previewsLive
        }
    }

    // Hover state layer
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        color: cardArea.containsMouse ? Theming.withAlpha(card._hoverColor, Theming.opacityHover) : "transparent"
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(2 * Theming.spacingMultiplier)

        MatusText {
            text: card.categoryName
            size: Theming.fontSizeLarger
            weight: MatusText.Weight.Medium
            color: card._textColor
        }

        MatusText {
            text: card.itemCount + (card.itemCount === 1 ? " widget" : " widgets")
            size: Theming.fontSizeSmaller
            color: card._textVariantColor
        }
    }

    MouseArea {
        id: cardArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            MatusSoundService.playUi("ui-nav")
            card.activated()
        }
    }
}

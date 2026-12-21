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

// Shared widget catalog card with live preview, add chip, and optional tune button
Rectangle {
    id: card

    property var entry: null
    property var catalog: null
    property bool previewsLive: false
    // Entrance cascade scalar (drawer page transitions); 1 = settled
    property real cascadeT: 1.0
    property real hoverScale: 1.02
    property real pressScale: 0.97
    // Overrides the size footer (e.g. sticker pinned count in Hub)
    property string subtitle: ""
    property bool showSettingsButton: false
    property var tone: null

    // Hover/press nudge, settled cards only (animated via _hoverFactor under cascadeT)
    property real _hoverFactor: 1.0

    readonly property bool _settled: card.cascadeT > 0.99
    readonly property bool _added: card.entry ? MatusWidgetRegistry.isEnabled(card.entry.id) : false
    readonly property string _sizeLabel: card.catalog && card.entry ? card.catalog.sizeLabel(card.entry) : ""
    readonly property string _footerSub: card.subtitle !== "" ? card.subtitle : card._sizeLabel
    readonly property var effTone: card.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _cardColor: card.effTone ? card.effTone.row : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    readonly property color _wellColor: card.effTone ? card.effTone.well : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
    readonly property color _textColor: card.effTone ? card.effTone.on : Theming.surfaceOn
    readonly property color _textVariantColor: card.effTone ? card.effTone.onVariant : Theming.surfaceVariantOn
    readonly property color _hoverColor: card.effTone ? card.effTone.on : Theming.surfaceOn

    signal toggleRequested
    signal settingsRequested

    function _syncHoverFactor() {
        _hoverFactor = card._settled ? (cardArea.containsPress ? pressScale : cardArea.containsMouse ? hoverScale : 1.0) : 1.0
    }

    Layout.fillWidth: true
    implicitHeight: Math.round(212 * Theming.paddingMultiplier)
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

        // Click surface under the footer buttons; toggles the widget on the desktop
        MouseArea {
            id: cardArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                MatusSoundService.playUi(card._added ? "ui-toggle-off" : "ui-toggle-on")
                card.toggleRequested()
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

            // Live preview well
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(148 * Theming.paddingMultiplier)
                color: card._wellColor

                BackgroundWidgetPreview {
                    anchors.fill: parent
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    catalog: card.catalog
                    entry: card.entry
                    previewActive: card.previewsLive
                }
            }

            // Name, size, Add chip and tune button
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(64 * Theming.paddingMultiplier)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
                    anchors.rightMargin: Math.round(10 * Theming.paddingMultiplier)
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.round(1 * Theming.spacingMultiplier)

                        MatusText {
                            Layout.fillWidth: true
                            text: card.entry ? card.entry.name : ""
                            size: Theming.fontSizeNormal
                            weight: MatusText.Weight.Medium
                            color: card._textColor
                            elide: Text.ElideRight
                        }

                        MatusText {
                            visible: card._footerSub !== ""
                            Layout.fillWidth: true
                            text: card._footerSub
                            size: Theming.fontSizeSmaller
                            color: card._textVariantColor
                            elide: Text.ElideRight
                        }
                    }

                    MatusChip {
                        Layout.alignment: Qt.AlignVCenter
                        size: MatusChip.Size.S
                        showIcon: false
                        text: card._added ? "Added" : "Add"
                        textAlignment: Text.AlignHCenter
                        active: card._added
                        soundEnabled: false
                        tone: card.effTone
                        onClicked: {
                            MatusSoundService.playUi(card._added ? "ui-toggle-off" : "ui-toggle-on")
                            card.toggleRequested()
                        }
                    }

                    MatusIconButton {
                        visible: card.showSettingsButton && card.entry && !!card.entry.settingsRoute
                        Layout.alignment: Qt.AlignVCenter
                        iconName: "tune"
                        buttonSize: Theming.iconCircleSize
                        iconSize: Theming.iconSizeSm
                        bgColor: card._added ? (card.effTone ? card.effTone.acc : Theming.primary) : (card.effTone ? card.effTone.pill : Theming.surfaceContainerHighest)
                        iconColor: card._added ? (card.effTone ? card.effTone.accOn : Theming.primaryOn) : (card.effTone ? card.effTone.on : Theming.surfaceOn)
                        restShape: MaterialShape.Shape.Circle
                        morphShape: MaterialShape.Shape.Cookie9Sided
                        onClicked: card.settingsRequested()
                    }
                }
            }
        }
    }
}

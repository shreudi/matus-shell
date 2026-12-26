pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Sliders
import qs.Components.Visual
import qs.Modules.Hub

// Expressive hero volume card with sound-bar sculpture and live M3 slider
Rectangle {
    id: root

    property string title: "Output"
    property string subtitle: ""
    property string activeIcon: "volume_up"
    property string mutedIcon: "volume_off"
    property int volume: 0
    property bool muted: false
    property bool isHero: true
    property int watermarkShape: MaterialShape.Shape.Clover8Leaf
    property var barWeights: [0.48, 0.85, 1.0, 0.72, 0.42]
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property bool _active: !root.muted && root.volume > 0
    readonly property real _normVol: root._active ? Math.max(0.0, Math.min(1.0, root.volume / 100.0)) : 0.0

    signal muteToggled
    signal volumeModified(int value)

    implicitHeight: contentRow.implicitHeight + Math.round((root.isHero ? 40 : 28) * Theming.paddingMultiplier)
    radius: Math.round((root.isHero ? 28 : 22) * Theming.radiusMultiplier)
    color: root.effTone.row
    z: slider.pressed ? 2 : 0
    scale: root.enabled ? (cardMouse.pressed ? 0.99 : (cardMouse.containsMouse ? 1.005 : 1.0)) : 1.0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover overlay
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.enabled && cardMouse.containsMouse
        color: Theming.withAlpha(root.effTone.on, Theming.opacityHover)
    }

    // Click ripple
    MatusRipple {
        id: cardRipple

        anchors.fill: parent
        cornerRadius: root.radius
        clip: true
        rippleColor: root.effTone.acc
        enabled: root.enabled
    }

    // Whole-card click toggles mute (sits behind slider & emblem button)
    MouseArea {
        id: cardMouse

        anchors.fill: parent
        hoverEnabled: root.enabled
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: {
            MatusSoundService.playUi(root.muted ? "ui-toggle-on" : "ui-toggle-off")
            root.muteToggled()
        }
    }

    // Clipped background watermark for the hero output card
    ClippingRectangle {
        visible: root.isHero
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        MaterialShape {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(-48 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(-54 * Theming.paddingMultiplier)
            implicitSize: Math.round(176 * Theming.paddingMultiplier)
            shape: root.watermarkShape
            color: Theming.withAlpha(root.effTone.acc, root._active ? 0.055 : 0.025)
            rotation: root._normVol * 25

            Behavior on rotation {
                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                }
            }
        }
    }

    RowLayout {
        id: contentRow

        anchors.fill: parent
        anchors.leftMargin: Math.round((root.isHero ? 24 : 18) * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round((root.isHero ? 24 : 18) * Theming.paddingMultiplier)
        anchors.topMargin: Math.round((root.isHero ? 20 : 14) * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round((root.isHero ? 20 : 14) * Theming.paddingMultiplier)
        spacing: Math.round((root.isHero ? 16 : 14) * Theming.spacingMultiplier)

        // Left interactive mute emblem
        Item {
            id: emblemBtn

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Math.round((root.isHero ? 78 : 52) * Theming.paddingMultiplier)
            Layout.preferredHeight: Layout.preferredWidth

            // Volume-reactive outer halo (Hero only)
            MaterialShape {
                visible: root.isHero
                anchors.centerIn: parent
                implicitSize: Math.round(78 * Theming.paddingMultiplier)
                shape: MaterialShape.Shape.VerySunny
                color: Theming.withAlpha(root.effTone.acc, root._active ? 0.16 : 0.05)
                scale: root._active ? (0.86 + 0.18 * root._normVol) : 0.78

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Morphing clickable badge
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round((root.isHero ? 54 : 46) * Theming.paddingMultiplier)
                shape: root._active ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                color: root._active ? root.effTone.acc : root.effTone.well
                scale: emblemMouse.pressed ? 0.92 : (emblemMouse.containsMouse ? 1.05 : 1.0)

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: !root._active ? root.mutedIcon : root.activeIcon
                fill: root._active ? 1.0 : 0.0
                color: root._active ? root.effTone.accOn : root.effTone.onVariant
                font.pixelSize: Math.round((root.isHero ? 26 : 22) * Theming.fontMultiplier)
            }

            MouseArea {
                id: emblemMouse

                anchors.fill: parent
                hoverEnabled: true
                enabled: root.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: root.muteToggled()
            }
        }

        // Middle volume metadata + thick tactile M3 slider
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(8 * Theming.spacingMultiplier)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * Theming.spacingMultiplier)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * Theming.spacingMultiplier)

                    DeviceMetaPill {
                        visible: root.isHero
                        tone: root.effTone
                        accentDot: true
                        dotColor: root._active ? root.effTone.acc : root.effTone.onVariant
                        text: root.title + (root.muted ? " · Muted" : " · Active")
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.isHero ? (root.subtitle || "No device") : root.title
                        color: root.effTone.on
                        size: Math.round((root.isHero ? 19 : 15) * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight
                    }

                    MatusText {
                        visible: !root.isHero && root.subtitle !== ""
                        Layout.fillWidth: true
                        text: root.subtitle
                        color: root.effTone.onVariant
                        size: Math.round(12 * Theming.fontMultiplier)
                        elide: Text.ElideRight
                    }
                }

                // Rounded percentage readout with smaller companion % suffix
                Row {
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: Math.round(1 * Theming.paddingMultiplier)
                    spacing: Math.round(2 * Theming.spacingMultiplier)

                    MatusText {
                        id: valueReadout

                        text: root.muted ? "Muted" : String(Math.round(slider.value))
                        color: root._active ? root.effTone.acc : root.effTone.onVariant
                        size: Math.round((root.muted ? 20 : (root.isHero ? 30 : 22)) * Theming.fontMultiplier)
                        weight: root.muted ? MatusText.Weight.DemiBold : MatusText.Weight.Bold
                        font.letterSpacing: (root.muted ? 0.4 : 1.4) * Theming.fontMultiplier
                        axes: ({
                                "wght": root.muted ? 600 : 650,
                                "wdth": 100,
                                "ROND": 100,
                                "opsz": Math.min(144, Math.max(6, valueReadout.size))
                            })
                        font.features: ({
                                "tnum": 1
                            })
                    }

                    MatusText {
                        id: percentSuffix

                        visible: !root.muted
                        anchors.baseline: valueReadout.baseline
                        text: "%"
                        color: root._active ? Theming.withAlpha(root.effTone.acc, 0.78) : root.effTone.onVariant
                        size: Math.round((root.isHero ? 16 : 13) * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        axes: ({
                                "wght": 600,
                                "wdth": 100,
                                "ROND": 100,
                                "opsz": Math.min(144, Math.max(6, percentSuffix.size))
                            })
                    }
                }
            }

            MatusSlider {
                id: slider

                Layout.fillWidth: true
                tone: root.effTone
                variant: MatusSlider.Variant.M
                from: 0
                to: 100
                stepSize: 1
                unit: "%"
                enabled: root.enabled
                active: root._active
                soundEnabled: false
                onMoved: root.volumeModified(Math.round(slider.value))

                Binding {
                    target: slider
                    property: "value"
                    value: root.volume
                    when: !slider.pressed
                    delayed: true
                }
            }
        }

        // Right reactive 5-bar acoustic sculpture (Hero only)
        Row {
            visible: root.isHero
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(5 * Theming.spacingMultiplier)

            Repeater {
                model: root.barWeights

                Rectangle {
                    required property real modelData

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(5 * Theming.paddingMultiplier)
                    height: Math.round((6 + 44 * root._normVol * modelData) * Theming.paddingMultiplier)
                    radius: width / 2
                    color: root._active ? root.effTone.acc : root.effTone.well
                    opacity: root._active ? (0.45 + 0.55 * modelData) : 0.6

                    Behavior on height {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }
        }
    }
}

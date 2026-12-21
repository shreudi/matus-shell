pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Barcode illustrator displaying Material 3 palette roles from Matugen
Item {
    id: root

    property var tone: null
    property bool transparentBg: false

    // Private hover inspection state
    property string _hoveredName: ""
    property color _hoveredColor: "transparent"

    // Key M3 role tokens in barcode rhythm with authentic varying line weights
    readonly property var _barcodeEntries: {
        var _dep = Theming.colors && Theming.currentTheme
        return [
            // Start Guard
            {
                name: "Primary",
                color: Theming.primary,
                weight: 1
            },
            {
                name: "Primary",
                color: Theming.primary,
                weight: 1
            },

            // Primary Family
            {
                name: "Primary",
                color: Theming.primary,
                weight: 4
            },
            {
                name: "On Primary",
                color: Theming.primaryOn,
                weight: 1
            },
            {
                name: "Primary Container",
                color: Theming.primaryContainer,
                weight: 3
            },
            {
                name: "On Primary Container",
                color: Theming.primaryContainerOn,
                weight: 1
            },
            {
                name: "Primary Fixed",
                color: Theming.primaryFixed,
                weight: 2
            },
            {
                name: "Primary Fixed Dim",
                color: Theming.primaryFixedDim,
                weight: 2
            },

            // Divider Guard
            {
                name: "Outline",
                color: Theming.outlineVariant,
                weight: 1
            },

            // Secondary Family
            {
                name: "Secondary",
                color: Theming.secondary,
                weight: 4
            },
            {
                name: "On Secondary",
                color: Theming.secondaryOn,
                weight: 1
            },
            {
                name: "Secondary Container",
                color: Theming.secondaryContainer,
                weight: 3
            },
            {
                name: "On Secondary Container",
                color: Theming.secondaryContainerOn,
                weight: 1
            },
            {
                name: "Secondary Fixed",
                color: Theming.secondaryFixed,
                weight: 2
            },
            {
                name: "Secondary Fixed Dim",
                color: Theming.secondaryFixedDim,
                weight: 1
            },

            // Center Guard
            {
                name: "Outline",
                color: Theming.outline,
                weight: 1
            },
            {
                name: "Outline",
                color: Theming.outline,
                weight: 1
            },

            // Tertiary Family
            {
                name: "Tertiary",
                color: Theming.tertiary,
                weight: 4
            },
            {
                name: "On Tertiary",
                color: Theming.tertiaryOn,
                weight: 1
            },
            {
                name: "Tertiary Container",
                color: Theming.tertiaryContainer,
                weight: 3
            },
            {
                name: "On Tertiary Container",
                color: Theming.tertiaryContainerOn,
                weight: 1
            },
            {
                name: "Tertiary Fixed",
                color: Theming.tertiaryFixed,
                weight: 2
            },

            // Divider Guard
            {
                name: "Outline",
                color: Theming.outlineVariant,
                weight: 1
            },

            // Surface & Containers
            {
                name: "Surface Bright",
                color: Theming.surfaceBright,
                weight: 2
            },
            {
                name: "Surface Container Highest",
                color: Theming.surfaceContainerHighest,
                weight: 3
            },
            {
                name: "Surface Container High",
                color: Theming.surfaceContainerHigh,
                weight: 3
            },
            {
                name: "Surface Container",
                color: Theming.surfaceContainer,
                weight: 3
            },
            {
                name: "Surface Container Low",
                color: Theming.surfaceContainerLow,
                weight: 2
            },
            {
                name: "Surface",
                color: Theming.surface,
                weight: 2
            },
            {
                name: "Surface Variant",
                color: Theming.surfaceVariant,
                weight: 2
            },
            {
                name: "On Surface",
                color: Theming.surfaceOn,
                weight: 1
            },

            // Divider Guard
            {
                name: "Outline",
                color: Theming.outline,
                weight: 1
            },

            // Error & Accent
            {
                name: "Error",
                color: Theming.error,
                weight: 3
            },
            {
                name: "Error Container",
                color: Theming.errorContainer,
                weight: 2
            },
            {
                name: "Inverse Primary",
                color: Theming.inversePrimary,
                weight: 3
            },
            {
                name: "Inverse Surface",
                color: Theming.inverseSurface,
                weight: 2
            },

            // End Guard
            {
                name: "Primary",
                color: Theming.primary,
                weight: 1
            },
            {
                name: "Primary",
                color: Theming.primary,
                weight: 1
            }
        ]
    }

    implicitHeight: Math.round(52 * Theming.paddingMultiplier)
    implicitWidth: parent ? parent.width : Math.round(400 * Theming.paddingMultiplier)

    // Barcode Card Container
    ClippingRectangle {
        id: barcodeCard

        anchors.fill: parent
        radius: root.transparentBg ? 0 : Math.round(18 * Theming.radiusMultiplier)
        color: root.transparentBg ? "transparent" : (root.tone ? root.tone.well : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency))

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: Math.round(6 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(6 * Theming.paddingMultiplier)
            anchors.leftMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(4 * Theming.spacingMultiplier)

            // Barcode Lines Row
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Math.round(2 * Theming.spacingMultiplier)

                Repeater {
                    model: root._barcodeEntries

                    Rectangle {
                        id: stripeRect

                        required property var modelData

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Layout.preferredWidth: modelData.weight
                        color: modelData.color
                        radius: Math.round(1.5 * Theming.radiusMultiplier)
                        opacity: root._hoveredName === "" || root._hoveredName === modelData.name ? 1.0 : 0.55

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered) {
                                    root._hoveredName = stripeRect.modelData.name
                                    root._hoveredColor = stripeRect.modelData.color
                                } else if (root._hoveredName === stripeRect.modelData.name) {
                                    root._hoveredName = ""
                                }
                            }
                        }

                        TapHandler {
                            onTapped: {
                                Quickshell.clipboardText = stripeRect.modelData.color.toString().toUpperCase()
                            }
                        }
                    }
                }
            }

            // Monospace Spec / Inspection Footer
            RowLayout {
                Layout.fillWidth: true
                spacing: Theming.spacingSm

                // Left: Active inspected token or default M3 spec label
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(8 * Theming.paddingMultiplier)
                        height: width
                        radius: width / 2
                        visible: root._hoveredName !== ""
                        color: root._hoveredColor
                    }

                    MatusText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root._hoveredName !== "" ? (root._hoveredName.toUpperCase() + " · " + root._hoveredColor.toString().toUpperCase()) : ("M3-PALETTE-SPEC · " + (Theming.isDark ? "DARK" : "LIGHT"))
                        family: Theming.fontFamilyMono
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                        color: root._hoveredName !== "" ? (root.tone ? root.tone.acc : Theming.primary) : (root.tone ? root.tone.on : Theming.surfaceVariantOn)
                        opacity: root._hoveredName !== "" ? 1.0 : 0.70

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                // Right: Scheme type or Custom palette badge
                MatusText {
                    Layout.alignment: Qt.AlignVCenter
                    text: Theming.isCustomSource ? (Theming.customSchemeLabel || MatusConfig.theme.customScheme || "CUSTOM").toUpperCase() + " · CUSTOM" : (MatusConfig.theme.matugenType || "TONAL-SPOT").toUpperCase().replace("SCHEME-", "") + " · LIVE"
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    color: root.tone ? root.tone.on : Theming.surfaceVariantOn
                    opacity: 0.60
                }
            }
        }
    }
}

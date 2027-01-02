pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Illustrator for display screen corners and bezel simulation
HubIllustratorCard {
    id: root

    readonly property color bezelColor: Theming.surfaceDim
    readonly property string cornerMode: MatusConfig.appearance.screenCorners.mode
    readonly property int cornerRadius: MatusConfig.appearance.screenCorners.radius
    readonly property real previewCornerSize: Math.max(4, Math.round(root.cornerRadius * 0.55 * Theming.radiusMultiplier))

    function cycleCornerMode() {
        const order = ["off", "always", "smart"]
        const idx = order.indexOf(root.cornerMode)
        const next = order[(idx + 1) % order.length]
        MatusConfig.appearance.screenCorners.mode = next
        MatusLogger.log("Set", "Screen corner mode cycled: " + next)
    }

    showHeader: false
    contentPadding: Math.round(12 * Theming.paddingMultiplier)
    implicitHeight: Math.round(180 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    // Viewport Stage
    Rectangle {
        id: monitorBezel

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Math.round(12 * Theming.radiusMultiplier)
        color: root.bezelColor
        clip: true

        // Screen Display Area with contrasting Hub tone background
        Rectangle {
            id: displayArea

            anchors.fill: parent
            anchors.topMargin: Math.round(10 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(8 * Theming.paddingMultiplier)
            anchors.leftMargin: Math.round(8 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(8 * Theming.paddingMultiplier)
            color: root.effTone.frame
            clip: true

            // Display screen icon watermark
            MaterialShapeIcon {
                anchors.centerIn: parent
                iconName: "desktop_windows"
                iconSize: Theming.iconSizeXXl
                padding: Math.round(10 * Theming.paddingMultiplier)
                restShape: MaterialShape.Shape.Cookie9Sided
                morphShape: MaterialShape.Shape.SoftBurst
                leapOnHover: true
                leapOnActive: true
                active: root.cornerMode !== "off"
                activeContainerColor: root.effTone.acc
                activeIconColor: root.effTone.accOn
                inactiveContainerColor: Theming.withAlpha(root.effTone.acc, 0.16)
                inactiveIconColor: root.effTone.acc
            }

            // 4 Bezel Simulation Corner Overlays
            Repeater {
                model: [
                    {
                        corner: RoundCorner.CornerEnum.TopLeft,
                        top: true,
                        left: true
                    },
                    {
                        corner: RoundCorner.CornerEnum.TopRight,
                        top: true,
                        left: false
                    },
                    {
                        corner: RoundCorner.CornerEnum.BottomLeft,
                        top: false,
                        left: true
                    },
                    {
                        corner: RoundCorner.CornerEnum.BottomRight,
                        top: false,
                        left: false
                    }
                ]

                RoundCorner {
                    id: cornerItem

                    required property var modelData

                    anchors.top: modelData?.top ? parent.top : undefined
                    anchors.bottom: modelData && !modelData.top ? parent.bottom : undefined
                    anchors.left: modelData?.left ? parent.left : undefined
                    anchors.right: modelData && !modelData.left ? parent.right : undefined
                    corner: modelData?.corner
                    implicitSize: root.previewCornerSize
                    color: root.bezelColor
                    opacity: root.cornerMode !== "off" ? 1.0 : 0.0

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.DefaultEffects
                        }
                    }

                    Behavior on implicitSize {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }
            }

            // Tap on display to cycle mode
            TapHandler {
                onTapped: root.cycleCornerMode()
            }
        }
    }
}

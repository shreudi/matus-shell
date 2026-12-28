pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Control Center bubble: tune icon, auto-expands to error-tinted recording pill when screen recording is active.
IslandBubble {
    id: root

    readonly property bool isRecording: MatusRecorderService.isRecording
    readonly property bool ccOpen: {
        const overlay = MatusOverlays.activeOverlay
        if (!overlay)
            return false
        return overlay.dashboardView === "controlcenter" || ((overlay.isPopout === true || overlay.isSidebar === true) && overlay.toggleWidgetId === "controlCenterToggle")
    }
    readonly property color materialOuterColor: root.isRecording ? Theming.error : (root.ccOpen ? Theming.primaryContainer : Theming.primary)
    readonly property color materialInnerColor: root.isRecording ? Theming.errorContainer : (root.ccOpen ? Theming.primaryContainerOn : Theming.primaryContainer)
    readonly property color materialIconColor: root.isRecording ? Theming.error : (root.ccOpen ? Theming.primaryContainer : Theming.primary)
    readonly property real btnSize: Math.max(18, Math.round(root.diameter * 0.6))
    readonly property real expandedContentWidth: recordRow.implicitWidth + Math.round(14 * Theming.paddingMultiplier)

    bubbleId: "bubble-controlcenter"
    autoExpanded: root.isRecording
    expandedWidth: root.diameter + root.expandedContentWidth
    onClicked: {
        if (root.island)
            root.island.toggleWithView("controlcenter")
    }

    Item {
        anchors.fill: parent
        clip: true
        z: 1

        transform: Matrix4x4 {
            matrix: root.deformMatrix
        }

        // Error-tinted wash over the bubble silhouette while recording is active
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: root.isMaterial ? Theming.withAlpha(Theming.errorContainer, 0.72) : Theming.withAlpha(Theming.error, 0.22)
            opacity: root.isRecording ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Tune icon / pulsing record dot pinned to the edge facing the island
        Item {
            width: root.diameter
            height: root.diameter
            x: root.isLeft ? (parent.width - width) : 0

            // Outer accent circle + inner scalloped container (M3 expressive badge)
            BubbleMaterialBadge {
                anchors.centerIn: parent
                visible: root.isMaterial
                diameter: root.diameter
                outerColor: root.materialOuterColor
                innerColor: root.materialInnerColor
                innerShape: root.isRecording ? MaterialShape.Shape.SoftBurst : (root.ccOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided)
                spinning: root.isMaterial && root.ccOpen && !root.isRecording
            }

            MatusIcon {
                anchors.centerIn: parent
                text: root.isRecording ? (MatusRecorderService.isPaused ? "pause" : "radio_button_checked") : "tune"
                fill: root.isMaterial ? 1 : 0
                font.pixelSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
                color: root.isMaterial ? root.materialIconColor : (root.isRecording ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull))

                SequentialAnimation on opacity {
                    running: root.visible && root.isRecording && !MatusRecorderService.isPaused
                    loops: Animation.Infinite

                    NumberAnimation {
                        to: Theming.opacityDisabled
                        duration: MatusMotion.durationLong2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }

                    NumberAnimation {
                        to: 1.0
                        duration: MatusMotion.durationLong2
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }
            }
        }

        // Recording elapsed time + direct stop button
        Row {
            id: recordRow

            x: root.isLeft ? Math.round((root.isMaterial ? 8 : 10) * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(4 * Theming.spacingMultiplier)
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Rectangle {
                readonly property real padH: root.isMaterial ? Math.round(8 * Theming.paddingMultiplier) : 0

                anchors.verticalCenter: parent.verticalCenter
                width: elapsedLabel.implicitWidth + padH * 2
                height: root.isMaterial ? root.btnSize : elapsedLabel.implicitHeight
                radius: height / 2
                color: root.isMaterial ? Theming.errorContainer : "transparent"

                MatusText {
                    id: elapsedLabel

                    anchors.centerIn: parent
                    text: MatusRecorderService.formattedElapsed
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: root.isMaterial ? Theming.errorContainerOn : Theming.surfaceOn
                    features: ({
                            "tnum": 1
                        })
                }
            }

            MatusIconButton {
                iconName: "stop"
                iconFill: root.isMaterial ? 1 : 0
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: !root.isMaterial
                bgColor: root.isMaterial ? Theming.error : "transparent"
                hoverColor: root.isMaterial ? Theming.errorContainer : Theming.withAlpha(Theming.error, Theming.opacityHover)
                rippleColor: root.isMaterial ? Theming.errorOn : Theming.withAlpha(Theming.error, Theming.opacityPress)
                iconColor: root.isMaterial ? Theming.errorOn : Theming.error
                hoverIconColor: root.isMaterial ? Theming.errorContainerOn : Theming.error
                onClicked: MatusRecorderService.stopRecording()
            }
        }
    }
}

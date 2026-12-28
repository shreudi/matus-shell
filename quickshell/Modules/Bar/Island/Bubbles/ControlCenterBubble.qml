pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

// Control Center bubble: tune icon, auto-expands to error-tinted recording pill when screen recording is active.
IslandBubble {
    id: root

    readonly property bool isRecording: MatusRecorderService.isRecording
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
            color: Theming.withAlpha(Theming.error, 0.22)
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

            MatusIcon {
                anchors.centerIn: parent
                text: root.isRecording ? (MatusRecorderService.isPaused ? "pause" : "radio_button_checked") : "tune"
                font.pixelSize: Theming.iconSize
                color: root.isRecording ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)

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

            x: root.isLeft ? Math.round(10 * Theming.paddingMultiplier) : (root.diameter + Math.round(2 * Theming.paddingMultiplier))
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(4 * Theming.spacingMultiplier)
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusText {
                anchors.verticalCenter: parent.verticalCenter
                text: MatusRecorderService.formattedElapsed
                family: Theming.fontFamilyMono
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: Theming.surfaceOn
                features: ({
                        "tnum": 1
                    })
            }

            MatusIconButton {
                iconName: "stop"
                buttonSize: root.btnSize
                iconSize: Theming.iconSizeSm
                flat: true
                bgColor: "transparent"
                hoverColor: Theming.withAlpha(Theming.error, Theming.opacityHover)
                rippleColor: Theming.withAlpha(Theming.error, Theming.opacityPress)
                iconColor: Theming.error
                hoverIconColor: Theming.error
                onClicked: MatusRecorderService.stopRecording()
            }
        }
    }
}

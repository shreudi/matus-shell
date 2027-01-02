pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Control Center bubble: tune icon, turns red with blinking record icon when recording; hover-expands to show time and pause status.
IslandBubble {
    id: root

    readonly property bool isRecording: MatusRecorderService.isRecording
    readonly property bool isPaused: MatusRecorderService.isPaused
    readonly property bool ccOpen: {
        const overlay = MatusOverlays.activeOverlay
        if (!overlay)
            return false
        return overlay.dashboardView === "controlcenter" || ((overlay.isPopout === true || overlay.isSidebar === true) && overlay.toggleWidgetId === "controlCenterToggle")
    }
    readonly property color _recordRed: "#e53935" // hardcode red on purpose
    readonly property color _recordRedContainer: "#93000A" // hardcode red on purpose
    readonly property color _recordWhite: "#ffffff" // hardcode white on purpose
    readonly property color materialOuterColor: root.ccOpen ? Theming.primaryContainer : Theming.primary
    readonly property color materialInnerColor: root.ccOpen ? Theming.primaryContainerOn : Theming.primaryContainer
    readonly property color materialIconColor: root.isRecording ? root._recordWhite : (root.ccOpen ? Theming.primaryContainer : Theming.primary)
    readonly property real pillInset: Math.round(3 * Theming.paddingMultiplier)
    readonly property real discGap: Math.round(2 * Theming.paddingMultiplier)
    readonly property real pillHeight: root.diameter - root.pillInset * 2
    readonly property real expandedContentWidth: recordPill.implicitWidth + root.pillInset + root.discGap

    bubbleId: "bubble-controlcenter"
    expanded: root.isHovered && root.isRecording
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

        // Tune icon / blinking red record icon pinned to the edge facing the island
        Item {
            width: root.diameter
            height: root.diameter
            x: root.isLeft ? (parent.width - width) : 0

            // Outer accent circle + inner scalloped container (M3 expressive badge)
            BubbleMaterialBadge {
                anchors.centerIn: parent
                visible: root.isMaterial && !root.isRecording
                diameter: root.diameter
                outerColor: root.materialOuterColor
                innerColor: root.materialInnerColor
                innerShape: root.ccOpen ? MaterialShape.Shape.Clover4Leaf : MaterialShape.Shape.Cookie9Sided
                spinning: root.isMaterial && root.ccOpen
            }

            // Plain muted-red bg circle while recording in Material mode (no scalloped shape)
            Rectangle {
                anchors.centerIn: parent
                visible: root.isMaterial && root.isRecording
                width: Math.max(Math.round(20 * Theming.paddingMultiplier), root.diameter - Math.round(4 * Theming.paddingMultiplier))
                height: width
                radius: width / 2
                color: root.isPaused ? Theming.secondaryContainer : root._recordRedContainer

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            BubbleIconMorph {
                id: bubbleIcon

                anchors.centerIn: parent
                iconName: root.isRecording ? (root.isPaused ? "pause" : "radio_button_checked") : "tune"
                iconFill: root.isMaterial ? 1 : 0
                iconSize: root.isMaterial ? Theming.iconSizeSm : Theming.iconSize
                iconColor: root.isMaterial ? (root.isRecording && root.isPaused ? Theming.secondaryContainerOn : root.materialIconColor) : (root.isRecording ? root._recordRed : Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull))

                SequentialAnimation {
                    id: blinkAnim

                    running: root.visible && root.isRecording && !root.isPaused
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        bubbleIcon.opacity = 1.0

                    MatusAnim {
                        target: bubbleIcon
                        property: "opacity"
                        type: MatusAnim.StandardLarge
                        to: Theming.opacityDisabled
                    }

                    MatusAnim {
                        target: bubbleIcon
                        property: "opacity"
                        type: MatusAnim.StandardLarge
                        to: 1.0
                    }
                }
            }
        }

        // Recording time pill revealed on hover
        Rectangle {
            id: recordPill

            x: root.isLeft ? root.pillInset : (root.diameter + root.discGap)
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: elapsedLabel.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
            implicitHeight: root.pillHeight
            radius: Theming.radiusPill
            color: root._recordRedContainer
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusText {
                id: elapsedLabel

                anchors.centerIn: parent
                text: MatusRecorderService.formattedElapsed
                family: Theming.fontFamilyMono
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: root._recordWhite
                features: ({
                        "tnum": 1
                    })
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: root

    property real buttonHeight: Math.round(44 * Theming.paddingMultiplier)
    property bool translucentBg: false

    readonly property bool paused: MatusRecorderService.isPaused
    readonly property color recordRed: "#e53935"
    readonly property color recordWhite: "#ffffff"
    readonly property color recordDotOverlay: Theming.withAlpha(recordWhite, 0.2)

    width: parent ? parent.width : 450
    height: Math.round(52 * Theming.paddingMultiplier)
    implicitHeight: height
    radius: height / 2
    color: root.translucentBg ? Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency) : Theming.surfaceContainer

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theming.spacing
        anchors.rightMargin: Theming.spacing
        anchors.topMargin: Theming.spacingSm
        anchors.bottomMargin: Theming.spacingSm
        spacing: Theming.spacingSm

        // Inner status pill badge — adapts width dynamically based on text content
        Rectangle {
            id: statusPill

            Layout.fillHeight: true
            Layout.preferredWidth: innerRow.implicitWidth + Theming.spacing + Theming.spacingLg
            radius: height / 2
            color: root.paused ? Theming.secondaryContainer : root.recordRed

            Behavior on Layout.preferredWidth {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            RowLayout {
                id: innerRow

                anchors.fill: parent
                anchors.leftMargin: Theming.spacing
                anchors.rightMargin: Theming.spacingLg
                spacing: Theming.spacingSm

                // Status Icon / Recording Indicator
                Item {
                    Layout.preferredWidth: Theming.iconCircleSize
                    Layout.preferredHeight: Theming.iconCircleSize

                    Rectangle {
                        id: dotBg

                        anchors.fill: parent
                        radius: width / 2
                        color: root.paused ? Theming.withAlpha(Theming.secondaryContainerOn, 0.15) : root.recordDotOverlay

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        fill: 1
                        text: root.paused ? "pause" : "fiber_manual_record"
                        color: root.paused ? Theming.secondaryContainerOn : root.recordWhite
                        font.pixelSize: root.paused ? Theming.iconSizeSm : Theming.iconSize

                        SequentialAnimation on opacity {
                            running: !root.paused
                            loops: Animation.Infinite

                            NumberAnimation {
                                to: Theming.opacityDisabled
                                duration: MatusMotion.durationLong2
                                easing.type: Easing.InOutQuad
                            }

                            NumberAnimation {
                                to: 1.0
                                duration: MatusMotion.durationLong2
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }
                }

                // Status Label & Timer Column
                ColumnLayout {
                    spacing: 0

                    MatusText {
                        text: root.paused ? "Paused" : "Recording"
                        color: root.paused ? Theming.secondaryContainerOn : root.recordWhite
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.DemiBold

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusText {
                        text: MatusRecorderService.formattedElapsed
                        color: root.paused ? Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacitySecondary) : root.recordWhite
                        family: Theming.fontFamilyMono
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.DemiBold

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }
            }
        }

        // Pause/Resume pill button
        Rectangle {
            id: pauseBtn

            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: height / 2
            color: !root.paused ? Theming.primaryContainer : Theming.primary

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusRipple {
                id: pauseRipple

                anchors.fill: parent
                cornerRadius: parent.radius
                rippleColor: !root.paused ? Theming.primaryContainerOn : Theming.primaryOn
            }

            MatusIcon {
                anchors.centerIn: parent
                text: !root.paused ? "pause" : "play_arrow"
                color: !root.paused ? Theming.primaryContainerOn : Theming.primaryOn
                font.pixelSize: Theming.iconSize
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => pauseRipple.triggerRipple(mouse.x, mouse.y)
                onClicked: MatusRecorderService.togglePause()
            }
        }

        // Stop circular button
        Rectangle {
            id: stopBtn

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: height
            Layout.fillHeight: true
            radius: height / 2
            color: root.recordRed

            MatusRipple {
                id: stopRipple

                anchors.fill: parent
                cornerRadius: parent.radius
                rippleColor: root.recordWhite
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "stop"
                color: root.recordWhite
                font.pixelSize: Theming.iconSize
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => stopRipple.triggerRipple(mouse.x, mouse.y)
                onClicked: MatusRecorderService.stopRecording()
            }
        }
    }
}

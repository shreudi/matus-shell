pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

Rectangle {
    id: root

    property real buttonHeight: Math.round(44 * Theming.paddingMultiplier)
    property bool translucentBg: false
    property bool vertical: false

    readonly property bool paused: MatusRecorderService.isPaused
    readonly property color recordRed: "#e53935"
    readonly property color recordWhite: "#ffffff"
    readonly property color recordDotOverlay: Theming.withAlpha(recordWhite, 0.2)

    width: parent ? parent.width : (root.vertical ? Math.round(68 * Theming.paddingMultiplier) : 450)
    height: root.vertical ? (parent ? parent.height : Math.round(220 * Theming.paddingMultiplier)) : Math.round(52 * Theming.paddingMultiplier)
    implicitWidth: root.vertical ? Math.round(68 * Theming.paddingMultiplier) : 450
    implicitHeight: root.vertical ? Math.round(220 * Theming.paddingMultiplier) : height
    radius: root.vertical ? Theming.radiusLg : height / 2
    color: root.translucentBg ? Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency) : Theming.surfaceContainer

    // Horizontal layout (Sidebar / bottom pinned banner)
    Loader {
        anchors.fill: parent
        active: !root.vertical
        visible: active
        sourceComponent: horizontalLayout
    }

    // Vertical layout (Dashboard side panel next to quick toggles)
    Loader {
        anchors.fill: parent
        active: root.vertical
        visible: active
        sourceComponent: verticalLayout
    }

    Component {
        id: horizontalLayout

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
                scale: hStatusHover.hovered ? 1.02 : 1.0
                transformOrigin: Item.Center

                transform: Translate {
                    y: hStatusHover.hovered ? Math.round(-1.5 * Theming.paddingMultiplier) : 0

                    Behavior on y {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                HoverHandler {
                    id: hStatusHover
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theming.withAlpha(root.paused ? Theming.secondaryContainerOn : root.recordWhite, hStatusHover.hovered ? Theming.opacityHover : 0)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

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
                            id: hDotIcon

                            anchors.centerIn: parent
                            fill: 1
                            text: root.paused ? "pause" : "radio_button_checked"
                            color: root.paused ? Theming.secondaryContainerOn : root.recordWhite
                            font.pixelSize: root.paused ? Theming.iconSizeSm : Theming.iconSize

                            SequentialAnimation {
                                running: !root.paused
                                loops: Animation.Infinite
                                onRunningChanged: if (!running)
                                    hDotIcon.opacity = 1.0

                                NumberAnimation {
                                    target: hDotIcon
                                    property: "opacity"
                                    to: Theming.opacityDisabled
                                    duration: MatusMotion.durationLong2
                                    easing.type: Easing.InOutQuad
                                }

                                NumberAnimation {
                                    target: hDotIcon
                                    property: "opacity"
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
            MatusButton {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                Layout.fillHeight: true
                size: MatusButton.Size.M
                showText: false
                iconName: !root.paused ? "pause" : "play_arrow"
                iconSize: Theming.iconSize
                customColor: !root.paused ? Theming.primaryContainer : Theming.primary
                customTextColor: !root.paused ? Theming.primaryContainerOn : Theming.primaryOn
                onClicked: MatusRecorderService.togglePause()
            }

            // Stop circular button
            MatusButton {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: height
                Layout.fillHeight: true
                size: MatusButton.Size.M
                showText: false
                iconName: "stop"
                iconSize: Theming.iconSize
                customColor: root.recordRed
                customTextColor: root.recordWhite
                onClicked: MatusRecorderService.stopRecording()
            }
        }
    }

    Component {
        id: verticalLayout

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theming.spacingXs
            spacing: Math.round(6 * Theming.spacingMultiplier)

            // Status pill badge
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: innerCol.implicitHeight + Theming.spacingSm * 2
                radius: Theming.radiusMd
                color: root.paused ? Theming.secondaryContainer : root.recordRed
                scale: vStatusHover.hovered ? 1.02 : 1.0
                transformOrigin: Item.Center

                transform: Translate {
                    y: vStatusHover.hovered ? Math.round(-1.5 * Theming.paddingMultiplier) : 0

                    Behavior on y {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }

                HoverHandler {
                    id: vStatusHover
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theming.withAlpha(root.paused ? Theming.secondaryContainerOn : root.recordWhite, vStatusHover.hovered ? Theming.opacityHover : 0)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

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

                ColumnLayout {
                    id: innerCol

                    anchors.centerIn: parent
                    width: parent.width - Theming.spacingSm * 2
                    spacing: Theming.spacingXs

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Theming.iconCircleSize
                        Layout.preferredHeight: Theming.iconCircleSize

                        Rectangle {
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
                            id: vDotIcon

                            anchors.centerIn: parent
                            fill: 1
                            text: root.paused ? "pause" : "radio_button_checked"
                            color: root.paused ? Theming.secondaryContainerOn : root.recordWhite
                            font.pixelSize: root.paused ? Theming.iconSizeSm : Theming.iconSize

                            SequentialAnimation {
                                running: !root.paused
                                loops: Animation.Infinite
                                onRunningChanged: if (!running)
                                    vDotIcon.opacity = 1.0

                                NumberAnimation {
                                    target: vDotIcon
                                    property: "opacity"
                                    to: Theming.opacityDisabled
                                    duration: MatusMotion.durationLong2
                                    easing.type: Easing.InOutQuad
                                }

                                NumberAnimation {
                                    target: vDotIcon
                                    property: "opacity"
                                    to: 1.0
                                    duration: MatusMotion.durationLong2
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.paused ? "Paused" : "Rec"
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
                        Layout.alignment: Qt.AlignHCenter
                        text: MatusRecorderService.formattedElapsed
                        color: root.paused ? Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacitySecondary) : root.recordWhite
                        family: Theming.fontFamilyMono
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.DemiBold
                        features: ({
                                "tnum": 1
                            })

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }
            }

            // Pause/Resume button
            MatusButton {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Math.round(44 * Theming.paddingMultiplier)
                size: MatusButton.Size.L
                restRadius: Theming.radiusMd
                showText: false
                iconName: !root.paused ? "pause" : "play_arrow"
                iconSize: Theming.iconSizeLg
                customColor: !root.paused ? Theming.primaryContainer : Theming.primary
                customTextColor: !root.paused ? Theming.primaryContainerOn : Theming.primaryOn
                onClicked: MatusRecorderService.togglePause()
            }

            // Stop button
            MatusButton {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(42 * Theming.paddingMultiplier)
                size: MatusButton.Size.M
                restRadius: Theming.radiusMd
                showText: false
                iconName: "stop"
                iconSize: Theming.iconSize
                customColor: root.recordRed
                customTextColor: root.recordWhite
                onClicked: MatusRecorderService.stopRecording()
            }
        }
    }
}

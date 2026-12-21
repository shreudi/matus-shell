pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false

    // Presets for quick switching
    readonly property var focusPresets: [5 * 60, 15 * 60, 20 * 60, 25 * 60, 30 * 60, 45 * 60, 50 * 60, 60 * 60, 90 * 60]
    readonly property var breakPresets: [3 * 60, 5 * 60, 10 * 60, 15 * 60, 20 * 60, 30 * 60]

    function onFocusClicked() {
        if (MatusPomodoroService.finished || MatusPomodoroService.mode !== 0) {
            MatusPomodoroService.setMode(0)
            return
        }
        if (!MatusPomodoroService.active)
            cycleFocusDuration()
    }

    function onBreakClicked() {
        if (MatusPomodoroService.finished || MatusPomodoroService.mode !== 1) {
            MatusPomodoroService.setMode(1)
            return
        }
        if (!MatusPomodoroService.active)
            cycleBreakDuration()
    }

    function cycleFocusDuration() {
        const cur = MatusPomodoroService.focusTime
        let nextIdx = (focusPresets.indexOf(cur) + 1) % focusPresets.length
        if (nextIdx < 0)
            nextIdx = 0
        MatusPomodoroService.setFocusDuration(focusPresets[nextIdx])
    }

    function cycleBreakDuration() {
        const cur = MatusPomodoroService.breakTime
        let nextIdx = (breakPresets.indexOf(cur) + 1) % breakPresets.length
        if (nextIdx < 0)
            nextIdx = 0
        MatusPomodoroService.setBreakDuration(breakPresets[nextIdx])
    }

    function resetEntrance() {
        heroAnim.reset()
        topBtnAnim.reset()
        bottomBtnAnim.reset()
        chipsAnim.reset()
    }

    function startEntrance() {
        heroAnim.start()
        topBtnAnim.start()
        bottomBtnAnim.start()
        chipsAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Theming.panelPadding
        anchors.rightMargin: Theming.panelPadding
        anchors.topMargin: Theming.panelPadding
        anchors.bottomMargin: Theming.panelPadding
        spacing: Theming.spacing

        Item {
            Layout.fillHeight: true
        }

        // Hero container hosting the circular dial and diagonal morphing squircle buttons
        Item {
            id: heroContainer

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(250 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(250 * Theming.paddingMultiplier)

            // Circular hero plate with progress ring and countdown digits
            Item {
                id: heroPlate

                anchors.centerIn: parent
                width: Math.round(224 * Theming.paddingMultiplier)
                height: width

                // Soft tinted circular background dish
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theming.withAlpha(MatusPomodoroService.mode === 0 ? Theming.primaryContainer : Theming.tertiaryContainer)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                // Progress Ring (Normal mode, empty when unstarted, animates fill on start, then depletes clockwise)
                MatusCircularProgress {
                    anchors.fill: parent
                    type: MatusCircularProgress.Type.Normal
                    animationType: MatusAnim.DefaultSpatial
                    countdown: !MatusPomodoroService.finished
                    value: MatusPomodoroService.finished ? 1.0 : ((MatusPomodoroService.active || MatusPomodoroService.remainingTime < MatusPomodoroService.duration) ? (MatusPomodoroService.duration > 0 ? (MatusPomodoroService.remainingTime / MatusPomodoroService.duration) : 0) : 0)
                    size: heroPlate.width
                    thickness: Math.round(6 * Theming.paddingMultiplier)
                    indicatorColor: MatusPomodoroService.finished ? Theming.primary : (MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary)
                    trackColor: Theming.withAlpha(Theming.surfaceContainerHighest, 0.4)
                    showStopIndicator: false
                    revealActive: root.isOpen
                }

                // Center countdown typography & session status (diagonal staircase alignment)
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.round(160 * Theming.paddingMultiplier)
                    spacing: Theming.spacingXs

                    MatusText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignLeft
                        text: {
                            if (MatusPomodoroService.finished)
                                return MatusPomodoroService.mode === 0 ? "FOCUS DONE!" : "BREAK OVER!"
                            return MatusPomodoroService.mode === 0 ? "POMODORO" : "SHORT BREAK"
                        }
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.Medium
                        font.letterSpacing: 1.5
                        color: MatusPomodoroService.finished ? Theming.primary : (MatusPomodoroService.mode === 0 ? Theming.primaryContainerOn : Theming.tertiaryContainerOn)

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: MatusPomodoroService.finished ? "00:00" : MatusPomodoroService.timeString
                        size: Math.round(48 * Theming.fontMultiplier)
                        axes: ({
                                "wght": 800,
                                "wdth": 105
                            })
                        font.features: {
                            "tnum": 1
                        }
                        color: MatusPomodoroService.finished ? Theming.primary : (MatusPomodoroService.mode === 0 ? Theming.primaryContainerOn : Theming.tertiaryContainerOn)
                    }

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: sessionLabel.implicitHeight

                        MatusText {
                            id: sessionLabel

                            anchors.right: parent.right
                            text: {
                                if (MatusPomodoroService.finished)
                                    return MatusPomodoroService.mode === 0 ? "TAKE A BREAK" : "READY TO FOCUS"
                                return "SESSION : " + (MatusPomodoroService.rotations + 1)
                            }
                            size: Theming.fontSizeSmallie
                            weight: MatusText.Weight.Medium
                            font.letterSpacing: 1.0
                            color: MatusPomodoroService.finished ? Theming.primary : (MatusPomodoroService.mode === 0 ? Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary) : Theming.withAlpha(Theming.tertiaryContainerOn, Theming.opacitySecondary))
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: !MatusPomodoroService.finished && !MatusPomodoroService.active && MatusPomodoroService.rotations > 0
                            onClicked: MatusPomodoroService.resetRotations()
                        }
                    }
                }

                PopAnim {
                    id: heroAnim

                    target: heroPlate
                    delayBase: 60
                }
            }

            // Top-Right morphing squircle button: Reset / Stop / Dismiss action
            MatusIconButton {
                id: topActionBtn

                anchors.top: heroPlate.top
                anchors.right: heroPlate.right
                anchors.topMargin: Math.round(4 * Theming.paddingMultiplier)
                anchors.rightMargin: Math.round(4 * Theming.paddingMultiplier)
                buttonSize: Math.round(62 * Theming.paddingMultiplier)
                iconSize: Math.round(26 * Theming.fontMultiplier)
                restShape: MaterialShape.Shape.Square
                morphShape: MaterialShape.Shape.Cookie9Sided
                engage: MatusIconButton.Engage.Morph
                iconName: {
                    if (MatusPomodoroService.finished)
                        return "close"
                    return MatusPomodoroService.active ? "stop" : "restart_alt"
                }
                bgColor: MatusPomodoroService.finished ? Theming.surfaceContainerHigh : (MatusPomodoroService.mode === 0 ? Theming.tertiaryContainer : Theming.primaryContainer)
                hoverColor: MatusPomodoroService.finished ? Theming.surfaceContainerHighest : (MatusPomodoroService.mode === 0 ? Theming.tertiary : Theming.primary)
                iconColor: MatusPomodoroService.finished ? Theming.surfaceOn : (MatusPomodoroService.mode === 0 ? Theming.tertiaryContainerOn : Theming.primaryContainerOn)
                hoverIconColor: MatusPomodoroService.finished ? Theming.surfaceOn : (MatusPomodoroService.mode === 0 ? Theming.tertiaryOn : Theming.primaryOn)
                z: 2
                onClicked: {
                    if (MatusPomodoroService.finished)
                        MatusPomodoroService.dismissFinished()
                    else if (MatusPomodoroService.active)
                        MatusPomodoroService.stop()
                    else
                        MatusPomodoroService.reset()
                }

                PopAnim {
                    id: topBtnAnim

                    target: topActionBtn
                    delayBase: 110
                }
            }

            // Bottom-Left morphing squircle button: Start / Pause / Next hero action
            MatusIconButton {
                id: bottomPlayBtn

                anchors.bottom: heroPlate.bottom
                anchors.left: heroPlate.left
                anchors.bottomMargin: Math.round(4 * Theming.paddingMultiplier)
                anchors.leftMargin: Math.round(4 * Theming.paddingMultiplier)
                buttonSize: Math.round(72 * Theming.paddingMultiplier)
                iconSize: Math.round(32 * Theming.fontMultiplier)
                restShape: MaterialShape.Shape.Square
                morphShape: MaterialShape.Shape.Circle
                engage: MatusIconButton.Engage.Morph
                iconName: {
                    if (MatusPomodoroService.finished)
                        return "arrow_forward"
                    return MatusPomodoroService.active ? "pause" : "play_arrow"
                }
                active: MatusPomodoroService.active || MatusPomodoroService.finished
                bgColor: {
                    if (MatusPomodoroService.finished)
                        return Theming.primary
                    if (MatusPomodoroService.active)
                        return MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary
                    return MatusPomodoroService.mode === 0 ? Theming.tertiary : Theming.primary
                }
                hoverColor: MatusPomodoroService.finished ? Theming.primary : (MatusPomodoroService.mode === 0 ? Theming.primary : Theming.tertiary)
                hoverIconColor: MatusPomodoroService.finished ? Theming.primaryOn : (MatusPomodoroService.mode === 0 ? Theming.primaryOn : Theming.tertiaryOn)
                iconColor: {
                    if (MatusPomodoroService.finished)
                        return Theming.primaryOn
                    if (MatusPomodoroService.active)
                        return MatusPomodoroService.mode === 0 ? Theming.primaryOn : Theming.tertiaryOn
                    return MatusPomodoroService.mode === 0 ? Theming.tertiaryOn : Theming.primaryOn
                }
                z: 2
                onClicked: {
                    if (MatusPomodoroService.finished)
                        MatusPomodoroService.advanceAndStart()
                    else if (MatusPomodoroService.active)
                        MatusPomodoroService.pause()
                    else
                        MatusPomodoroService.start()
                }

                PopAnim {
                    id: bottomBtnAnim

                    target: bottomPlayBtn
                    delayBase: 150
                }
            }
        }

        // Quick Setting Chips (Focus / Break / Auto-continue / Skip)
        RowLayout {
            id: bottomChips

            Layout.alignment: Qt.AlignHCenter
            spacing: Theming.spacing

            MatusButton {
                size: MatusButton.Size.M
                iconName: "alarm"
                text: Math.round(MatusPomodoroService.focusTime / 60) + "m"
                active: MatusPomodoroService.mode === 0
                onClicked: root.onFocusClicked()
            }

            MatusButton {
                size: MatusButton.Size.M
                iconName: "coffee"
                text: Math.round(MatusPomodoroService.breakTime / 60) + "m"
                active: MatusPomodoroService.mode === 1
                onClicked: root.onBreakClicked()
            }

            MatusButton {
                size: MatusButton.Size.M
                iconName: "autorenew"
                text: MatusPomodoroService.autoContinue ? "Auto: On" : "Auto: Off"
                active: MatusPomodoroService.autoContinue
                onClicked: MatusPomodoroService.autoContinue = !MatusPomodoroService.autoContinue
            }

            MatusButton {
                size: MatusButton.Size.M
                showText: false
                iconName: "skip_next"
                onClicked: MatusPomodoroService.skip()
            }

            FadeAnim {
                id: chipsAnim

                target: bottomChips
                delayBase: 190
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    property bool retained: false
    property string inputDigits: ""
    readonly property bool isRunningOrPaused: MatusTimerService.active || (MatusTimerService.remainingMs !== MatusTimerService.setSeconds * 1000 && MatusTimerService.setSeconds > 0) || MatusTimerService.overflowing

    readonly property string inputDisplay: {
        let padded = inputDigits.padStart(6, "0")
        let h = padded.substring(0, 2)
        let m = padded.substring(2, 4)
        let s = padded.substring(4, 6)
        return h + "h " + m + "m " + s + "s"
    }

    function parseInputToSeconds() {
        let padded = inputDigits.padStart(6, "0")
        let h = parseInt(padded.substring(0, 2), 10) || 0
        let m = parseInt(padded.substring(2, 4), 10) || 0
        let s = parseInt(padded.substring(4, 6), 10) || 0
        return (h * 3600) + (m * 60) + s
    }

    function appendDigit(d) {
        if (inputDigits.length >= 6)
            return
        if (inputDigits === "" && (d === "0" || d === "00"))
            return
        inputDigits += d
        if (inputDigits.length > 6)
            inputDigits = inputDigits.substring(0, 6)
    }

    function backspace() {
        if (inputDigits.length > 0)
            inputDigits = inputDigits.substring(0, inputDigits.length - 1)
    }

    function setPreset(seconds) {
        inputDigits = ""
        MatusTimerService.setDuration(seconds)
        MatusTimerService.start()
    }

    function syncRetain() {
        if (isOpen && !retained) {
            retained = true
            MatusTimerService.retain()
        } else if (!isOpen && retained) {
            retained = false
            MatusTimerService.release()
        }
    }

    onIsOpenChanged: syncRetain()

    Component.onCompleted: syncRetain()

    Component.onDestruction: {
        if (retained) {
            retained = false
            MatusTimerService.release()
        }
    }

    // Slide-in from the right on open and tab switches (directional shared-axis)
    transform: Translate {
        id: rootSlide
    }

    RevealAnim {
        target: root
        trigger: isOpen
        slide: rootSlide
        offset: Math.round(-48 * Theming.paddingMultiplier)
        delayBase: 40
    }

    // Setting mode: numpad and quick presets
    ColumnLayout {
        id: settingCol

        anchors.fill: parent
        anchors.leftMargin: Theming.panelPadding
        anchors.rightMargin: Theming.panelPadding
        anchors.topMargin: Theming.panelPadding
        anchors.bottomMargin: Theming.panelPadding
        spacing: Theming.spacingSm
        visible: !root.isRunningOrPaused

        transform: Translate {
            id: settingSlide
        }

        RevealAnim {
            target: settingCol
            trigger: !root.isRunningOrPaused
            slide: settingSlide
            offset: Math.round(-48 * Theming.paddingMultiplier)
        }

        // Quick Preset Chips
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theming.spacing

            Repeater {
                model: [
                    {
                        "label": "1m",
                        "sec": 60
                    },
                    {
                        "label": "5m",
                        "sec": 300
                    },
                    {
                        "label": "10m",
                        "sec": 600
                    },
                    {
                        "label": "15m",
                        "sec": 900
                    },
                    {
                        "label": "30m",
                        "sec": 1800
                    }
                ]

                delegate: MatusButton {
                    required property var modelData

                    size: MatusButton.Size.S
                    showIcon: false
                    text: modelData.label
                    textAlignment: Text.AlignHCenter
                    onClicked: root.setPreset(modelData.sec)
                }
            }
        }

        // Hero Time Input Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(56 * Theming.paddingMultiplier)
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

            MatusText {
                anchors.centerIn: parent
                text: root.inputDigits.length > 0 ? root.inputDisplay : "00h 00m 00s"
                size: Theming.fontSizeDisplay
                weight: MatusText.Weight.DemiBold
                color: root.inputDigits.length > 0 ? Theming.surfaceOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
            }
        }

        // Numpad Grid
        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: 3
            columnSpacing: Theming.spacingSm
            rowSpacing: Theming.spacingSm

            Repeater {
                model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "00", "0", "DEL"]

                delegate: MatusButton {
                    required property string modelData

                    size: MatusButton.Size.S
                    showIcon: modelData === "DEL"
                    iconName: modelData === "DEL" ? "backspace" : ""
                    showText: modelData !== "DEL"
                    text: modelData !== "DEL" ? modelData : ""
                    textAlignment: Text.AlignHCenter
                    Layout.preferredWidth: Math.round(86 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(38 * Theming.paddingMultiplier)
                    onClicked: {
                        if (modelData === "DEL")
                            root.backspace()
                        else
                            root.appendDigit(modelData)
                    }
                }
            }
        }

        // Keep the start action pinned to the card's bottom edge
        Item {
            Layout.fillHeight: true
        }

        // Start Button
        MatusButton {
            readonly property bool canStart: root.parseInputToSeconds() > 0

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(270 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(42 * Theming.paddingMultiplier)
            size: MatusButton.Size.M
            text: "Start"
            textAlignment: Text.AlignHCenter
            customColor: canStart ? Theming.primary : Theming.withAlpha(Theming.surfaceContainerHighest, 0.5)
            customTextColor: canStart ? Theming.primaryOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacityDisabled)
            enabled: canStart
            onClicked: {
                const secs = root.parseInputToSeconds()
                if (secs > 0) {
                    MatusTimerService.setDuration(secs)
                    MatusTimerService.start()
                }
            }
        }
    }

    // Running countdown mode
    ColumnLayout {
        id: countdownCol

        anchors.fill: parent
        anchors.leftMargin: Theming.panelPadding
        anchors.rightMargin: Theming.panelPadding
        anchors.topMargin: Theming.panelPadding
        anchors.bottomMargin: Theming.panelPadding
        spacing: Theming.spacingMd
        visible: root.isRunningOrPaused

        transform: Translate {
            id: countdownSlide
        }

        RevealAnim {
            target: countdownCol
            trigger: root.isRunningOrPaused
            slide: countdownSlide
            offset: Math.round(-48 * Theming.paddingMultiplier)
        }

        Item {
            Layout.fillHeight: true
        }

        // Expressive Material 3 thick circular progress ring
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(230 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(230 * Theming.paddingMultiplier)

            TimerRing {
                anchors.fill: parent
                value: MatusTimerService.progress
                countdown: true
                overrun: MatusTimerService.isNegative || MatusTimerService.overflowing
                size: parent.width
                thickness: Math.round(22 * Theming.paddingMultiplier)
                indicatorColor: MatusTimerService.isNegative ? Theming.error : Theming.primary
                trackColor: Theming.withAlpha(Theming.primaryContainer, 0.45)
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingXs

                MatusText {
                    Layout.alignment: Qt.AlignHCenter
                    text: MatusTimerService.timeString
                    size: Math.round(38 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    color: MatusTimerService.isNegative ? Theming.error : Theming.surfaceOn
                }

                MatusText {
                    Layout.alignment: Qt.AlignHCenter
                    text: MatusTimerService.overflowing ? "Overrun" : (MatusTimerService.active ? "Counting down" : "Paused")
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: MatusTimerService.isNegative ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        // Controls: +1:00, Reset, Pause/Resume
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theming.spacingSm

            MatusButton {
                size: MatusButton.Size.M
                showIcon: false
                text: "+1:00"
                textAlignment: Text.AlignHCenter
                Layout.preferredWidth: Math.round(86 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(44 * Theming.paddingMultiplier)
                customColor: Theming.surfaceContainerHigh
                customTextColor: Theming.surfaceOn
                onClicked: MatusTimerService.addMinute()
            }

            MatusButton {
                size: MatusButton.Size.M
                text: "Reset"
                textAlignment: Text.AlignHCenter
                Layout.preferredWidth: Math.round(92 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(44 * Theming.paddingMultiplier)
                customColor: Theming.surfaceContainerHigh
                customTextColor: Theming.surfaceOn
                onClicked: {
                    root.inputDigits = ""
                    MatusTimerService.stop()
                }
            }

            MatusButton {
                size: MatusButton.Size.M
                text: MatusTimerService.active ? "Pause" : "Resume"
                textAlignment: Text.AlignHCenter
                Layout.preferredWidth: Math.round(118 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(44 * Theming.paddingMultiplier)
                customColor: MatusTimerService.active ? Theming.surfaceContainerHighest : Theming.primary
                customTextColor: MatusTimerService.active ? Theming.surfaceOn : Theming.primaryOn
                onClicked: {
                    if (MatusTimerService.active)
                        MatusTimerService.pause()
                    else
                        MatusTimerService.start()
                }
            }
        }
    }
}

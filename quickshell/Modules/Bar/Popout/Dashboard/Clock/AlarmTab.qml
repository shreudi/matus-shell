pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Overlays
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    property var bar: null
    property bool isAddingAlarm: false
    property string editingAlarmId: ""
    property string pendingDeleteId: ""
    property int newHour: 7
    property int newMinute: 0
    property string newLabel: ""
    property var newDays: [] // 0=Mon..6=Sun

    readonly property var dayLetters: ["M", "T", "W", "T", "F", "S", "S"]
    readonly property var dayNames: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property var ringingAlarm: MatusAlarmService.alarms.find(a => a.id === MatusAlarmService.ringingAlarmId) ?? null

    function openAddSheet() {
        editingAlarmId = ""
        const now = new Date()
        const totalMinutes = Math.floor(now.getMinutes() / 5) * 5 + 5
        newHour = (now.getHours() + Math.floor(totalMinutes / 60)) % 24
        newMinute = totalMinutes % 60
        newLabel = ""
        labelInput.text = ""
        newDays = []
        isAddingAlarm = true
    }

    function openEditSheet(alarm) {
        if (!alarm)
            return
        editingAlarmId = alarm.id
        const parts = String(alarm.time || "07:00").split(":").map(Number)
        newHour = parts[0] || 0
        newMinute = parts[1] || 0
        newLabel = alarm.label || ""
        labelInput.text = newLabel
        newDays = alarm.days ? [...alarm.days] : []
        isAddingAlarm = true
    }

    function requestDeleteAlarm(alarm) {
        pendingDeleteId = alarm.id
        const label = alarm.label ? " • " + alarm.label : ""
        deletePopup.show("Delete alarm?", (alarm.time || "07:00") + label, "This cannot be undone.", "Delete")
    }

    function toggleNewDay(d) {
        if (newDays.includes(d)) {
            newDays = newDays.filter(x => x !== d)
        } else {
            newDays = [...newDays, d].sort((a, b) => a - b)
        }
    }

    function saveAlarm() {
        const timeStr = String(newHour).padStart(2, "0") + ":" + String(newMinute).padStart(2, "0")
        if (editingAlarmId !== "") {
            MatusAlarmService.updateAlarm(editingAlarmId, {
                "label": newLabel.trim(),
                "time": timeStr,
                "days": newDays
            })
        } else {
            MatusAlarmService.addAlarm({
                "id": Date.now().toString(36) + Math.random().toString(36).slice(2, 6),
                "label": newLabel.trim(),
                "time": timeStr,
                "enabled": true,
                "days": newDays,
                "lastFiredKey": ""
            })
        }
        isAddingAlarm = false
        editingAlarmId = ""
    }

    onIsOpenChanged: {
        if (!isOpen) {
            isAddingAlarm = false
            editingAlarmId = ""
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
        offset: Math.round(48 * Theming.paddingMultiplier)
        delayBase: 40
    }

    // Alarms list view
    ColumnLayout {
        id: listCol

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingMd
        visible: !root.isAddingAlarm

        transform: Translate {
            id: listSlide
        }

        RevealAnim {
            target: listCol
            trigger: !root.isAddingAlarm
            slide: listSlide
            offset: Math.round(48 * Theming.paddingMultiplier)
        }

        // Header with Add Button
        RowLayout {
            Layout.fillWidth: true

            MatusButton {
                Layout.fillWidth: true
                size: MatusButton.Size.S
                iconName: "add"
                text: "Add"
                textAlignment: Text.AlignHCenter
                customColor: Theming.primary
                customTextColor: Theming.primaryOn
                onClicked: root.openAddSheet()
            }
        }

        // Ringing banner: first-class stop affordance (the bar widget only mirrors state)
        Rectangle {
            Layout.fillWidth: true
            visible: MatusAlarmService.ringing
            radius: Theming.radiusMd
            color: Theming.errorContainer
            height: bannerCol.implicitHeight + Theming.panelPadding * 2

            ColumnLayout {
                id: bannerCol

                anchors.fill: parent
                anchors.margins: Theming.panelPadding
                spacing: Theming.spacing

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theming.spacing

                    MatusIcon {
                        text: "notifications_active"
                        font.pixelSize: Theming.iconSize
                        color: Theming.errorContainerOn
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.ringingAlarm && root.ringingAlarm.label ? "Alarm ringing — " + root.ringingAlarm.label + " • " + (root.ringingAlarm.time || "") : "Alarm ringing"
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.Medium
                        color: Theming.errorContainerOn
                    }
                }

                MatusButton {
                    Layout.fillWidth: true
                    size: MatusButton.Size.S
                    text: "Stop"
                    textAlignment: Text.AlignHCenter
                    customColor: Theming.error
                    customTextColor: Theming.errorOn
                    onClicked: MatusAlarmService.stop()
                }
            }
        }

        // Empty state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: MatusAlarmService.alarms.length === 0

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: "access_alarms"
                    font.pixelSize: Math.round(44 * Theming.fontMultiplier)
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }

                MatusText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No alarms configured"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                }
            }
        }

        // Alarms list
        MatusFadeFlickable {
            id: alarmFlickable

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: alarmColumn.implicitHeight
            visible: MatusAlarmService.alarms.length > 0

            Column {
                id: alarmColumn

                width: alarmFlickable.width
                spacing: Theming.spacingMd

                Repeater {
                    model: ScriptModel {
                        // Track by id so toggling an alarm updates its delegate in
                        // place instead of recreating it (which would kill Behaviors).
                        objectProp: "id"
                        values: MatusAlarmService.alarms
                    }

                    delegate: Rectangle {
                        id: alarmCard

                        required property var modelData
                        readonly property bool hasLabel: !!modelData.label && modelData.label.length > 0

                        width: alarmColumn.width
                        height: cardCol.implicitHeight + Theming.panelPadding * 2
                        radius: Theming.radiusMd
                        color: modelData.enabled ? Theming.withAlpha(Theming.primaryContainer, 0.4) : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                        opacity: modelData.enabled ? 1 : Theming.opacityDisabled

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

                        ColumnLayout {
                            id: cardCol

                            anchors.fill: parent
                            anchors.margins: Theming.panelPadding
                            spacing: Theming.spacing

                            // Top row: time, label, toggle
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theming.spacing

                                MatusText {
                                    text: alarmCard.modelData.time || "07:00"
                                    size: Theming.fontSizeTitle
                                    weight: MatusText.Weight.DemiBold
                                }

                                MatusText {
                                    visible: alarmCard.hasLabel
                                    text: "•"
                                    size: Theming.fontSizeSmaller
                                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                }

                                MatusText {
                                    Layout.fillWidth: true
                                    visible: alarmCard.hasLabel
                                    text: alarmCard.modelData.label || ""
                                    size: Theming.fontSizeLarge
                                    weight: MatusText.Weight.DemiBold
                                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                                    elide: Text.ElideRight
                                }

                                Item {
                                    Layout.fillWidth: true
                                    visible: !alarmCard.hasLabel
                                }

                                MatusToggleSwitch {
                                    checked: !!alarmCard.modelData.enabled
                                    onToggled: MatusAlarmService.toggleAlarm(alarmCard.modelData.id)
                                }
                            }

                            // Bottom row: days summary, actions
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theming.spacingSm

                                MatusText {
                                    Layout.fillWidth: true
                                    text: MatusAlarmService.daysSummary(alarmCard.modelData.days)
                                    size: Theming.fontSizeSmallie
                                    weight: MatusText.Weight.DemiBold
                                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                                    elide: Text.ElideRight
                                }

                                MatusButton {
                                    size: MatusButton.Size.XXS
                                    showText: false
                                    iconName: "edit"
                                    customColor: Theming.withAlpha(Theming.primary, 0.15)
                                    customTextColor: Theming.primary
                                    onClicked: root.openEditSheet(alarmCard.modelData)
                                }

                                MatusButton {
                                    size: MatusButton.Size.XXS
                                    showText: false
                                    iconName: "delete_outline"
                                    customColor: Theming.withAlpha(Theming.error, 0.15)
                                    customTextColor: Theming.error
                                    onClicked: root.requestDeleteAlarm(alarmCard.modelData)
                                }
                            }
                        }
                    }
                }
            }

            ScrollBar.vertical: MatusScrollBar {
                flickable: alarmFlickable
            }
        }
    }

    // Add / edit alarm sheet
    ColumnLayout {
        id: sheetCol

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingLg
        visible: root.isAddingAlarm

        transform: Translate {
            id: sheetSlide
        }

        RevealAnim {
            target: sheetCol
            trigger: root.isAddingAlarm
            slide: sheetSlide
            offset: Math.round(48 * Theming.paddingMultiplier)
        }

        // Header: Back button + Save button
        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacingSm

            MatusButton {
                size: MatusButton.Size.S
                showText: false
                iconName: "arrow_back"
                onClicked: {
                    root.isAddingAlarm = false
                    root.editingAlarmId = ""
                }
            }

            MatusButton {
                Layout.fillWidth: true
                size: MatusButton.Size.S
                iconName: "save"
                text: "Save"
                textAlignment: Text.AlignHCenter
                customColor: Theming.primary
                customTextColor: Theming.primaryOn
                onClicked: root.saveAlarm()
            }
        }

        // Hero Time Input Card (interactive hour & minute display with scroll & click)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(90 * Theming.paddingMultiplier)
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

            RowLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingMd

                // Hour Box
                Rectangle {
                    implicitWidth: Math.round(72 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(70 * Theming.paddingMultiplier)
                    radius: Theming.radiusMd
                    color: Theming.primaryContainer

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 0

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: String(root.newHour).padStart(2, "0")
                            size: Math.round(36 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: Theming.primaryContainerOn
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0)
                                root.newHour = (root.newHour + 1) % 24
                            else
                                root.newHour = (root.newHour - 1 + 24) % 24
                        }
                        onClicked: root.newHour = (root.newHour + 1) % 24
                    }
                }

                MatusText {
                    text: ":"
                    size: Math.round(36 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                }

                // Minute Box
                Rectangle {
                    implicitWidth: Math.round(72 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(70 * Theming.paddingMultiplier)
                    radius: Theming.radiusMd
                    color: Theming.primaryContainer

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 0

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: String(root.newMinute).padStart(2, "0")
                            size: Math.round(36 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                            color: Theming.primaryContainerOn
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0)
                                root.newMinute = (root.newMinute + 5) % 60
                            else
                                root.newMinute = (root.newMinute - 5 + 60) % 60
                        }
                        onClicked: root.newMinute = (root.newMinute + 5) % 60
                    }
                }
            }
        }

        // Repeat Days Row
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theming.spacingSm

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Theming.spacingSm

                Repeater {
                    model: 7

                    delegate: MatusButton {
                        required property int index

                        readonly property bool selected: root.newDays.includes(index)

                        size: MatusButton.Size.XS
                        showIcon: false
                        text: root.dayLetters[index]
                        textAlignment: Text.AlignHCenter
                        active: selected
                        onClicked: root.toggleNewDay(index)
                    }
                }
            }
        }

        StyledTextInput {
            id: labelInput

            Layout.fillWidth: true
            placeholderText: "Alarm name (optional)"
            onTextEdited: t => root.newLabel = t
        }

        Item {
            Layout.fillHeight: true
        }
    }

    // Delete confirmation (its own centered modal window)
    MatusConfirmPopup {
        id: deletePopup

        bar: root.bar
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: MatusAlarmService.deleteAlarm(root.pendingDeleteId)
    }
}

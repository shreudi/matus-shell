pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Live clock preview rendering the active clock format selection.
MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    // Meridian split out of the formatted time so am/pm renders as a small accent suffix
    readonly property var _timeParts: Qt.formatTime(systemClock.date, MatusConfig.services.clock.format).split(/[: ]/)
    readonly property string _meridian: {
        for (const part of _timeParts)
            if (/^(am|pm)$/i.test(part))
                return part
        return ""
    }
    readonly property string _timeMain: _timeParts.filter(part => !/^(am|pm)$/i.test(part)).join(":")

    implicitWidth: parent ? parent.width : 0
    implicitHeight: Math.round(210 * Theming.paddingMultiplier)
    Layout.fillWidth: true
    color: root.effTone.row

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "schedule"
            title: "Clock format"
            subtitle: MatusConfig.services.clock.format === "hh:mm" ? "24-hour clock" : MatusConfig.services.clock.format === "h:mm ap" ? "12-hour with lowercase am/pm" : "12-hour with uppercase AM/PM"
            tone: root.effTone
        }

        // Live preview stage
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg

            // Format pattern chip
            MatusChip {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                showIcon: false
                text: MatusConfig.services.clock.format
                textAlignment: Text.AlignHCenter
                size: MatusChip.Size.XXS
                tone: root.effTone
                active: true
                clickable: false
                nudgeOnHover: false
            }

            // Centered live time
            Row {
                anchors.centerIn: parent
                spacing: Math.round(10 * Theming.spacingMultiplier)

                MatusText {
                    id: timeText

                    text: root._timeMain
                    size: Math.round(46 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    color: root.effTone.on
                }

                MatusText {
                    visible: root._meridian !== ""
                    text: root._meridian
                    size: Math.round(18 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    color: root.effTone.acc
                    anchors.baseline: timeText.baseline
                }
            }
        }

        // Format selector
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theming.spacingMultiplier)

            Item {
                Layout.fillWidth: true
            }

            MatusConnectedButton {
                tone: root.effTone
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["24h", "am/pm", "AM/PM"]
                currentIndex: MatusConfig.services.clock.format === "hh:mm" ? 0 : MatusConfig.services.clock.format === "h:mm ap" ? 1 : 2
                onSelected: function (index) {
                    const format = index === 0 ? "hh:mm" : index === 1 ? "h:mm ap" : "h:mm AP"
                    MatusConfig.services.clock.format = format
                    MatusLogger.log("Set", "Clock format: " + format)
                }
            }
        }
    }
}

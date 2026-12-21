pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Battery specifications card with staggered reveal on open
Rectangle {
    id: root

    property bool active: false
    readonly property string levelText: MatusBatteryService.isPresent ? (MatusBatteryService.percentage + "%" + (MatusBatteryService.isCharging ? " (Charging)" : "")) : "AC Connected"
    readonly property string capacityText: MatusBatteryService.isPresent ? MatusBatteryService.capacity : "--"
    readonly property string voltageText: MatusBatteryService.isPresent ? MatusBatteryService.voltage : "--"
    readonly property string healthText: MatusBatteryService.isPresent ? (MatusBatteryService.healthSupported ? MatusBatteryService.healthCondition : "Unsupported") : "--"
    readonly property color healthColor: root.healthText === "Good" ? Theming.primary : root.healthText === "Fair" ? Theming.tertiary : root.healthText === "Poor" ? Theming.error : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
    readonly property string deviceName: (MatusSystemService.hostname !== "" && MatusSystemService.hostname !== "Linux Device") ? MatusSystemService.hostname : MatusBatteryService.modelName

    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Math.round(6 * Theming.spacingMultiplier)

        // Card header
        MatusText {
            id: titleText

            text: "Battery Info"
            color: Theming.surfaceOn
            size: Theming.fontSizeLarger
            weight: MatusText.Weight.DemiBold
            Layout.topMargin: Math.round(4 * Theming.spacingMultiplier)
            Layout.bottomMargin: Math.round(14 * Theming.spacingMultiplier)
            opacity: 0.0

            RevealAnim {
                target: titleText
                trigger: root.active
                delayBase: 80
            }
        }

        // Info item rows
        InfoRow {
            label: "Level"
            value: root.levelText
            active: root.active
            delay: 120
            Layout.fillWidth: true
        }

        InfoRow {
            label: "Capacity"
            value: root.capacityText
            active: root.active
            delay: 150
            Layout.fillWidth: true
        }

        InfoRow {
            label: "Voltage"
            value: root.voltageText
            active: root.active
            delay: 180
            Layout.fillWidth: true
        }

        InfoRow {
            label: "Health"
            value: root.healthText
            valueColor: root.healthColor
            active: root.active
            delay: 210
            Layout.fillWidth: true
        }

        InfoRow {
            label: "Device"
            value: root.deviceName
            active: root.active
            delay: 240
            Layout.fillWidth: true
        }

        // Bottom spacer to keep top alignment
        Item {
            Layout.fillHeight: true
        }
    }

    component InfoRow: RowLayout {
        id: rowRoot

        property string label: ""
        property string value: ""
        property color valueColor: Theming.surfaceOn
        property int delay: 100
        property bool active: false

        spacing: Theming.spacingSm
        opacity: 0.0

        MatusText {
            text: rowRoot.label + " :"
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.Medium
        }

        MatusText {
            text: rowRoot.value
            color: rowRoot.valueColor
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.DemiBold
            elide: Text.ElideRight
            Layout.fillWidth: true
            font.features: ({
                    "tnum": 1
                })
        }

        RevealAnim {
            target: rowRoot
            trigger: rowRoot.active
            delayBase: rowRoot.delay
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Modules.Bar.Popout.Dashboard.Battery
import qs.Modules.Bar.Popout.PowerProfile.Components

Item {
    id: root

    property bool isOpen: false
    property var bar: null
    readonly property int cardWidth: Math.round(320 * Theming.paddingMultiplier)
    readonly property int topCardHeight: Math.round(210 * Theming.paddingMultiplier)
    readonly property int bottomCardHeight: Math.round(80 * Theming.paddingMultiplier)
    readonly property int totalWidth: cardWidth * 2 + Theming.spacingMd
    readonly property int totalHeight: topCardHeight + Theming.spacingMd + bottomCardHeight

    implicitWidth: totalWidth
    implicitHeight: totalHeight

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        // Top row: Liquid cell hero + battery info card
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.topCardHeight
            spacing: Theming.spacingMd

            // Live liquid battery cell
            BatteryHeroCard {
                id: heroCard

                active: root.isOpen
                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                Layout.preferredHeight: root.topCardHeight
            }

            // Detailed battery info specifications
            BatteryInfoCard {
                id: infoCard

                active: root.isOpen
                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                Layout.preferredHeight: root.topCardHeight
            }
        }

        // Bottom row: Battery health fill + power profile selector
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.bottomCardHeight
            spacing: Theming.spacingMd

            // On AC power this reports power source instead of health
            HealthFillCard {
                id: healthCard

                active: root.isOpen
                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                Layout.preferredHeight: root.bottomCardHeight
            }

            // Power profile selector card
            BatteryPowerProfileCard {
                id: profileCard

                visible: MatusPowerProfileService.available
                active: root.isOpen
                Layout.fillWidth: true
                Layout.preferredWidth: root.cardWidth
                Layout.preferredHeight: root.bottomCardHeight
            }
        }
    }
}

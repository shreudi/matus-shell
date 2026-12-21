pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons

// Power profile selector card
Rectangle {
    id: root

    property bool active: false

    readonly property string activeProfile: MatusPowerProfileService.activeProfile

    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Theming.panelPadding
        anchors.rightMargin: Theming.panelPadding
        anchors.topMargin: Math.round(8 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(8 * Theming.paddingMultiplier)
        spacing: Math.round(6 * Theming.spacingMultiplier)

        MatusConnectedButton {
            id: profilePicker

            Layout.alignment: Qt.AlignHCenter
            opacity: 0.0
            mode: MatusConnectedButton.Mode.TextAndIcon
            model: [
                {
                    "text": "Saver",
                    "icon": "energy_savings_leaf"
                },
                {
                    "text": "Balanced",
                    "icon": "airwave"
                },
                {
                    "text": "Perf",
                    "icon": "rocket_launch"
                }
            ]
            currentIndex: root.activeProfile === "power-saver" ? 0 : root.activeProfile === "performance" ? 2 : 1
            onSelected: index => MatusPowerProfileService.setProfile(["power-saver", "balanced", "performance"][index])

            RevealAnim {
                target: profilePicker
                trigger: root.active
                fromScale: 0.95
                delayBase: 180
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub

// Left-side vertical floating status bar illustration.
Item {
    id: root

    property var tone: null
    property real cardHeight: 0
    property real barWidth: Math.round(36 * Theming.paddingMultiplier)

    // Responsive height: proportional to card height (~68%), keeping generous clearance from corners
    readonly property real autoBarHeight: {
        if (cardHeight <= 0)
            return Math.round(150 * Theming.paddingMultiplier)
        return Math.min(Math.round(180 * Theming.paddingMultiplier), Math.max(Math.round(138 * Theming.paddingMultiplier), Math.round(cardHeight * 0.80)))
    }

    property real barHeight: autoBarHeight

    readonly property var effTone: root.tone ?? HubRegistry.cardTone("bar")
    readonly property color barBgColor: effTone.row
    readonly property color accColor: effTone.acc
    readonly property color pillMuted: Theming.withAlpha(root.accColor, 0.28)

    implicitWidth: root.barWidth
    implicitHeight: root.barHeight
    width: root.barWidth
    height: root.barHeight

    // Floating Bar Capsule
    Rectangle {
        id: barCapsule

        anchors.fill: parent
        radius: width / 2
        color: root.barBgColor

        Column {
            anchors.centerIn: parent
            spacing: Math.round(8 * Theming.spacingMultiplier)

            // 1. Top Section (Notification dot + Workspaces capsule)
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(4 * Theming.spacingMultiplier)

                Rectangle {
                    width: Math.round(14 * Theming.paddingMultiplier)
                    height: width
                    radius: width / 2
                    color: root.accColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Rectangle {
                    width: Math.round(22 * Theming.paddingMultiplier)
                    height: Math.round(26 * Theming.paddingMultiplier)
                    radius: width / 2
                    color: root.pillMuted
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            // 2. Middle Section (Active focal clock/workspace capsule)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(22 * Theming.paddingMultiplier)
                height: Math.round(36 * Theming.paddingMultiplier)
                radius: width / 2
                color: root.accColor
                opacity: 0.95
            }

            // 3. Bottom Section (Quick Settings capsule + Power dot)
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(4 * Theming.spacingMultiplier)

                Rectangle {
                    width: Math.round(22 * Theming.paddingMultiplier)
                    height: Math.round(26 * Theming.paddingMultiplier)
                    radius: width / 2
                    color: root.pillMuted
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Rectangle {
                    width: Math.round(14 * Theming.paddingMultiplier)
                    height: width
                    radius: width / 2
                    color: root.accColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}

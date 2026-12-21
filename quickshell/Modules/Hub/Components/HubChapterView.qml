pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Modules.Hub

// Two-column Chapter surface (header, sidebar, content host)
ColumnLayout {
    id: root

    required property HubState hubState
    readonly property alias currentItem: chapterContent.currentItem

    readonly property var tone: HubRegistry.toneFor(root.hubState.currentChapterSlug)

    spacing: Math.round(16 * Theming.spacingMultiplier)

    HubChapterHeader {
        Layout.fillWidth: true
        Layout.topMargin: Math.round(8 * Theming.paddingMultiplier)
        Layout.leftMargin: Math.round(8 * Theming.paddingMultiplier)
        Layout.rightMargin: Math.round(8 * Theming.paddingMultiplier)
        hubState: root.hubState
    }

    Rectangle {
        id: chapterCard

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Math.round(36 * Theming.radiusMultiplier)
        color: root.tone.bg
        clip: true

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        // Base hover sink keeps delivery agent's hoveredLeafItemFound true (see gotchas §14)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(36 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(24 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(32 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(24 * Theming.paddingMultiplier)
            spacing: Math.round(28 * Theming.spacingMultiplier)

            HubChapterSidebar {
                Layout.preferredWidth: Math.round(280 * Theming.paddingMultiplier)
                Layout.maximumWidth: Math.round(280 * Theming.paddingMultiplier)
                Layout.minimumWidth: Math.round(280 * Theming.paddingMultiplier)
                Layout.fillWidth: false
                Layout.fillHeight: true
                chapterSlug: root.hubState.currentChapterSlug
                hubState: root.hubState
            }

            HubChapterContent {
                id: chapterContent

                Layout.fillWidth: true
                Layout.fillHeight: true
                hubState: root.hubState
            }
        }
    }
}

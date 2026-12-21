pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Modules.Bar.Popout.Dashboard.Music

Item {
    id: root

    property bool isOpen: false
    property int activeTab: 0
    readonly property var player: MatusMprisService.activePlayer
    property bool cavaRetained: false
    readonly property int leftColWidth: Math.round(420 * Theming.paddingMultiplier)
    readonly property int rightColWidth: Math.round(410 * Theming.paddingMultiplier)
    readonly property int topRowHeight: Math.round(170 * Theming.paddingMultiplier)
    readonly property int bottomRowHeight: Math.round(200 * Theming.paddingMultiplier)
    readonly property int totalHeight: topRowHeight + Theming.spacingMd + bottomRowHeight

    // Bubble-up from the hero "Listening from" link so the popout can close
    signal focusRequested

    function syncCavaRetain() {
        if (isOpen) {
            cavaReleaseTimer.stop()
            if (!root.cavaRetained) {
                root.cavaRetained = true
                MatusCavaService.retain()
            }
            return
        }

        if (root.cavaRetained && !cavaReleaseTimer.running)
            cavaReleaseTimer.restart()
    }

    implicitWidth: leftColWidth + Theming.spacingMd + rightColWidth
    implicitHeight: totalHeight

    onIsOpenChanged: root.syncCavaRetain()

    Component.onCompleted: root.syncCavaRetain()

    Component.onDestruction: {
        cavaReleaseTimer.stop()
        if (root.cavaRetained)
            MatusCavaService.release()
    }

    Timer {
        id: cavaReleaseTimer

        interval: 7000
        onTriggered: {
            if (root.cavaRetained && !root.isOpen) {
                root.cavaRetained = false
                MatusCavaService.release()
            }
        }
    }

    // Blurred album backdrop: masked to the controls deck + tab card shapes,
    // reading through their translucent fills (not the hero card)
    MusicBackdrop {
        anchors.fill: parent
        isOpen: root.isOpen
        player: root.player
        leftColWidth: root.leftColWidth
        rightColWidth: root.rightColWidth
        topRowHeight: root.topRowHeight
        bottomRowHeight: root.bottomRowHeight
        cardHeight: root.totalHeight - tabs.implicitHeight - Theming.spacingMd
    }

    RowLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        // Left Column: Hero Art + Controls Deck
        ColumnLayout {
            Layout.preferredWidth: root.leftColWidth
            Layout.preferredHeight: root.totalHeight
            Layout.fillHeight: true
            spacing: Theming.spacingMd

            // Top: Hero Artwork Card
            MusicHeroArtwork {
                Layout.fillWidth: true
                Layout.preferredHeight: root.topRowHeight
                isOpen: root.isOpen
                player: root.player
                onFocusRequested: root.focusRequested()
            }

            // Bottom: Controls Deck Card
            MusicControlsDeck {
                Layout.fillWidth: true
                Layout.preferredHeight: root.bottomRowHeight
                isOpen: root.isOpen
                player: root.player
            }
        }

        // Right Column: Music tabs strip + showcase tab card
        ColumnLayout {
            Layout.preferredWidth: root.rightColWidth
            Layout.preferredHeight: root.totalHeight
            Layout.fillHeight: true
            spacing: Theming.spacingMd

            MusicTabCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                isOpen: root.isOpen
                player: root.player
                activeTab: root.activeTab
            }

            MatusTabStrip {
                id: tabs

                Layout.fillWidth: true
                isOpen: root.isOpen
                activeTab: root.activeTab
                onTabSelected: tab => root.activeTab = tab
                tabs: [
                    {
                        "icon": "graphic_eq",
                        "title": "Visualiser",
                        "shape": MaterialShape.Shape.Cookie4Sided
                    },
                    {
                        "icon": "lyrics",
                        "title": "Lyrics",
                        "shape": MaterialShape.Shape.Cookie6Sided
                    },
                    {
                        "icon": "settings",
                        "title": "Settings",
                        "shape": MaterialShape.Shape.Gem
                    }
                ]
            }
        }
    }
}

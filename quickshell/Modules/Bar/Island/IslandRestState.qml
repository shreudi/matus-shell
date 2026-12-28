pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Osd.Components
import qs.Modules.Bar.Island.Widgets

Item {
    id: root

    enum Mode {
        Idle,
        Media,
        OsdText,
        OsdProgress,
        Workspace
    }

    property var bar: null
    property bool isHovered: false
    property bool expanded: false
    property bool suppressed: false
    readonly property bool isWorkspaceActive: wsItem ? wsItem.active : false

    // Active mode priority: Workspace → Progress OSD → Text OSD → Media → Idle
    readonly property int activeMode: {
        if (root.suppressed)
            return IslandRestState.Mode.Idle
        if (wsItem && wsItem.active)
            return IslandRestState.Mode.Workspace
        if (MatusConfig.bar.island.osd && MatusOsdModel.progressActive)
            return IslandRestState.Mode.OsdProgress
        if (MatusConfig.bar.island.osd && MatusOsdModel.textActive)
            return IslandRestState.Mode.OsdText
        if (MatusConfig.bar.island.media && hasMedia)
            return IslandRestState.Mode.Media
        return IslandRestState.Mode.Idle
    }

    readonly property var activePlayer: MatusMprisService.activePlayer
    readonly property bool hasMedia: activePlayer !== null && activePlayer.isPlaying

    readonly property string osdLabel: MatusOsdModel.progressMuted ? "Mute" : Math.round(MatusOsdModel.progressValue) + "%"

    signal clicked

    implicitWidth: {
        const baseWidth = Math.round(180 * Theming.paddingMultiplier)
        if (activeMode === IslandRestState.Mode.Workspace)
            return Math.max(baseWidth, wsItem ? wsItem.implicitWidth : 0)
        if (activeMode === IslandRestState.Mode.OsdProgress)
            return Math.max(baseWidth, progressOsd ? progressOsd.implicitWidth : 0)
        if (activeMode === IslandRestState.Mode.OsdText)
            return Math.max(baseWidth, textOsd ? textOsd.implicitWidth : 0)
        if (activeMode === IslandRestState.Mode.Media)
            return Math.max(baseWidth, (mediaItem ? mediaItem.implicitWidth : 0) + Math.round(32 * Theming.paddingMultiplier))
        return Math.max(baseWidth, (idleItem ? idleItem.implicitWidth : 0) + Math.round(32 * Theming.paddingMultiplier))
    }
    implicitHeight: Theming.islandHeight
    width: implicitWidth
    height: implicitHeight

    // Interaction mouse area: delegates clicks to expand when not in workspace mode
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: root.activeMode !== IslandRestState.Mode.Workspace
        onClicked: root.clicked()
    }

    // Centered content container hosting all rest modes
    Item {
        id: contentStack

        anchors.fill: parent
        scale: root.expanded ? 0.92 : 1.0
        transformOrigin: Item.Center

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        // Mode 0: Transient workspace flash
        IslandWorkspaces {
            id: wsItem

            anchors.centerIn: parent
            suppressed: root.suppressed
            opacity: root.activeMode === IslandRestState.Mode.Workspace ? 1 : 0
            scale: root.activeMode === IslandRestState.Mode.Workspace ? 1.0 : 0.92
            transformOrigin: Item.Center
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Mode 1: Progress OSD (Volume, Brightness, Battery)
        OsdProgress {
            id: progressOsd

            anchors.fill: parent
            chromeEnabled: false
            color: "transparent"
            iconName: MatusOsdModel.progressIcon
            value: MatusOsdModel.progressValue / 100
            label: root.osdLabel
            opacity: root.activeMode === IslandRestState.Mode.OsdProgress ? 1 : 0
            scale: root.activeMode === IslandRestState.Mode.OsdProgress ? 1.0 : 0.92
            transformOrigin: Item.Center
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Mode 2: Text OSD (Network, Bluetooth, Caps Lock, Layout)
        OsdText {
            id: textOsd

            anchors.centerIn: parent
            chromeEnabled: false
            color: "transparent"
            iconName: MatusOsdModel.textIcon
            text: MatusOsdModel.textText
            opacity: root.activeMode === IslandRestState.Mode.OsdText ? 1 : 0
            scale: root.activeMode === IslandRestState.Mode.OsdText ? 1.0 : 0.92
            transformOrigin: Item.Center
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Mode 3: Media playback
        IslandMedia {
            id: mediaItem

            anchors.centerIn: parent
            active: !root.suppressed && root.activeMode === IslandRestState.Mode.Media
            opacity: root.activeMode === IslandRestState.Mode.Media ? 1 : 0
            scale: root.activeMode === IslandRestState.Mode.Media ? 1.0 : 0.92
            transformOrigin: Item.Center
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Mode 4: Idle glances — clock and weather
        IslandIdle {
            id: idleItem

            anchors.centerIn: parent
            opacity: root.activeMode === IslandRestState.Mode.Idle ? 1 : 0
            scale: root.activeMode === IslandRestState.Mode.Idle ? 1.0 : 0.92
            transformOrigin: Item.Center
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }
    }
}

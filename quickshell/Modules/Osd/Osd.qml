pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Osd.Components

Item {
    id: root

    property var barRef: null

    readonly property bool _isDynamicIslandMode: (root.barRef ? root.barRef.geometry.isDynamicIslandActive : false) && MatusConfig.bar.island.osd
    readonly property bool _showProgressOsd: !root._isDynamicIslandMode && MatusOsdModel.progressActive
    readonly property bool _showTextOsd: !root._isDynamicIslandMode && MatusOsdModel.textActive

    on_ShowProgressOsdChanged: {
        if (root._showProgressOsd && !osdProgressLoader.active)
            osdProgressLoader.active = true
    }

    on_ShowTextOsdChanged: {
        if (root._showTextOsd && !osdTextLoader.active)
            osdTextLoader.active = true
    }

    // Volume shortcuts are PC fallbacks; XF86Audio is left to wireplumber to avoid double-stepping
    GlobalShortcut {
        appid: "matushell"
        name: "volumeUp"
        description: "Volume up"
        onPressed: {
            const newVol = Math.max(0, Math.min(100, MatusAudioService.outputVolume + 5))
            MatusAudioService.setOutputVolume(newVol)
            MatusLogger.log("OSD", "Volume up: " + newVol)
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "volumeDown"
        description: "Volume down"
        onPressed: {
            const newVol = Math.max(0, Math.min(100, MatusAudioService.outputVolume - 5))
            MatusAudioService.setOutputVolume(newVol)
            MatusLogger.log("OSD", "Volume down: " + newVol)
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "volumeMute"
        description: "Toggle mute"
        onPressed: {
            MatusAudioService.toggleOutputMute()
            MatusLogger.log("OSD", "Mute toggled: " + MatusAudioService.outputMuted)
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "brightnessUp"
        description: "Brightness up"
        onPressed: {
            const newBri = Math.max(1, Math.min(100, MatusDisplayService.brightness + 5))
            MatusDisplayService.setBrightness(newBri)
            MatusLogger.log("OSD", "Brightness up: " + newBri)
        }
    }

    GlobalShortcut {
        appid: "matushell"
        name: "brightnessDown"
        description: "Brightness down"
        onPressed: {
            const newBri = Math.max(1, Math.min(100, MatusDisplayService.brightness - 5))
            MatusDisplayService.setBrightness(newBri)
            MatusLogger.log("OSD", "Brightness down: " + newBri)
        }
    }

    // Progress OSD (lazy-init-then-persist)
    LazyLoader {
        id: osdProgressLoader

        active: false

        OsdPanelWindow {
            barRef: root.barRef
            implicitWidth: osdBar.implicitWidth
            implicitHeight: osdBar.implicitHeight + Theming.spacingMd
            visible: root._showProgressOsd || osdBar._showProgress > 0

            OsdProgress {
                id: osdBar

                property bool _ready: false
                property real _showProgress: (_ready && root._showProgressOsd) ? 1 : 0

                iconName: MatusOsdModel.progressIcon
                value: MatusOsdModel.progressMuted ? 0 : MatusOsdModel.progressValue / 100
                label: MatusOsdModel.progressMuted ? "Mute" : Math.round(MatusOsdModel.progressValue) + "%"
                opacity: root._showProgressOsd ? 1 : _showProgress
                transformOrigin: Item.Top
                scale: _showProgress * 0.08 + 0.92
                y: Theming.spacingMd + (1 - _showProgress) * -Theming.spacingMd
                layer.enabled: _showProgress > 0 && _showProgress < 1
                layer.smooth: true
                Component.onCompleted: _ready = true

                Behavior on _showProgress {
                    MatusAnim {
                        type: MatusAnim.StandardSmall
                    }
                }
            }
        }
    }

    // Text OSD (lazy-init-then-persist)
    LazyLoader {
        id: osdTextLoader

        active: false

        OsdPanelWindow {
            barRef: root.barRef
            implicitWidth: textOsdInner.implicitWidth
            implicitHeight: textOsdInner.implicitHeight + Theming.spacingMd
            visible: root._showTextOsd || textOsdInner._showProgress > 0

            OsdText {
                id: textOsdInner

                property bool _ready: false
                property real _showProgress: (_ready && root._showTextOsd) ? 1 : 0

                iconName: MatusOsdModel.textIcon
                text: MatusOsdModel.textText
                opacity: root._showTextOsd ? 1 : _showProgress
                transformOrigin: Item.Top
                scale: _showProgress * 0.08 + 0.92
                y: Theming.spacingMd + (1 - _showProgress) * -Theming.spacingMd
                layer.enabled: _showProgress > 0 && _showProgress < 1
                layer.smooth: true
                Component.onCompleted: _ready = true

                Behavior on _showProgress {
                    MatusAnim {
                        type: MatusAnim.StandardSmall
                    }
                }
            }
        }
    }
}

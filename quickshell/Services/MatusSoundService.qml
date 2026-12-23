pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import qs.Core

Item {
    id: root

    readonly property var keys: ({
            uiClick: "ui-click",
            uiNav: "ui-nav",
            uiToggleOn: "ui-toggle-on",
            uiToggleOff: "ui-toggle-off",
            switchAltOn: "switch-alt-on",
            switchAltOff: "switch-alt-off",
            uiTick: "ui-tick",
            keyType: "key-type",
            keyDelete: "key-delete",
            editEnter: "edit-enter",
            editExit: "edit-exit",
            gridSweepEnter: "grid-sweep-enter",
            gridSweepExit: "grid-sweep-exit",
            widgetSelect: "widget-select",
            widgetSnap: "widget-snap",
            panelOpen: "panel-open",
            panelClose: "panel-close",
            overviewOpen: "overview-open",
            overviewClose: "overview-close",
            lockscreen: "lockscreen",
            unlockscreen: "unlockscreen",
            chargingStarted: "charging-started",
            powerUnplug: "power-unplug",
            lowBattery: "low-battery",
            deviceAdded: "device-added",
            deviceRemoved: "device-removed",
            cameraShutter: "camera-shutter",
            colorPicker: "color-picker",
            recordingStart: "recording-start",
            recordingStop: "recording-stop",
            complete: "complete",
            alarm: "alarm",
            notification: "notification",
            message: "message",
            dialogInformation: "dialog-information",
            dialogWarning: "dialog-warning",
            dialogError: "dialog-error",
            bell: "bell",
            trashEmpty: "trash-empty"
        })

    property real _lastUiSoundMs: 0
    property real _lastPanelSoundMs: 0
    property bool _pwPlayProbed: false

    readonly property var _categoryMap: ({
            "ui-click": "ui",
            "ui-nav": "ui",
            "ui-toggle-on": "ui",
            "ui-toggle-off": "ui",
            "switch-alt-on": "ui",
            "switch-alt-off": "ui",
            "ui-tick": "ui",
            "key-type": "ui",
            "key-delete": "ui",
            "edit-enter": "ui",
            "edit-exit": "ui",
            "grid-sweep-enter": "ui",
            "grid-sweep-exit": "ui",
            "widget-select": "ui",
            "widget-snap": "ui",
            "panel-open": "panel",
            "panel-close": "panel",
            "overview-open": "overview",
            "overview-close": "overview",
            "lockscreen": "lock",
            "unlockscreen": "lock",
            "charging-started": "power",
            "power-unplug": "power",
            "low-battery": "power",
            "device-added": "power",
            "device-removed": "power",
            "camera-shutter": "capture",
            "screen-capture": "capture",
            "screenshot": "capture",
            "color-picker": "capture",
            "pick-color": "capture",
            "recording-start": "capture",
            "record-start": "capture",
            "recording-stop": "capture",
            "record-stop": "capture",
            "complete": "timers",
            "alarm": "timers",
            "alarm-clock-elapsed": "timers",
            "notification": "notifications",
            "message": "notifications",
            "message-new-instant": "notifications",
            "dialog-information": "system",
            "info": "system",
            "dialog-warning": "system",
            "warning": "system",
            "alert": "system",
            "dialog-error": "system",
            "error": "system",
            "bell": "system",
            "trash-empty": "system"
        })

    function _isCategoryAllowed(category: string): bool {
        const snd = MatusConfig.services.sound
        switch (category) {
        case "ui":
            return snd.uiInteractions
        case "panel":
            return snd.panels
        case "overview":
            return snd.overview
        case "lock":
            return snd.lockUnlock
        case "power":
            return snd.powerBattery
        case "capture":
            return snd.captureRecording
        case "timers":
            return snd.timersAlarms
        case "notifications":
            return snd.notifications && !MatusNotificationService.dndEnabled
        default:
            return true
        }
    }

    function _volumeForCategory(category: string): int {
        const snd = MatusConfig.services.sound
        if (category === "timers" || category === "notifications")
            return snd.alertsVolume
        return snd.uiVolume
    }

    function _playUnchecked(nameOrPath: string, volPercent: int): void {
        if (volPercent <= 0)
            return
        const vol = Math.max(0.01, Math.min(1.0, volPercent / 100.0))
        const effects = soundPoolLoader.item ? soundPoolLoader.item.effects : null
        const target = effects ? effects[nameOrPath] : null
        if (target) {
            if (typeof target.playWithVolume === "function") {
                target.playWithVolume(vol)
            } else if (target.status === SoundEffect.Ready) {
                target.volume = vol
                target.play()
            }
            return
        }

        const isExplicitPath = nameOrPath.startsWith("/") || nameOrPath.startsWith("file://")
        if (!isExplicitPath && soundPoolLoader.active && !soundPoolLoader.item)
            return
        let path = ""
        if (isExplicitPath) {
            path = nameOrPath.replace(/^file:\/\//, "")
        } else {
            MatusLogger.warn("Snd", "Unknown sound key, falling back to freedesktop .oga: " + nameOrPath)
            path = "/usr/share/sounds/freedesktop/stereo/" + nameOrPath + ".oga"
        }

        if (!path)
            return
        if (!root._pwPlayProbed) {
            root._pwPlayProbed = true
            pwPlayCheck.running = true
        }
        Quickshell.execDetached(["pw-play", "--volume", vol.toFixed(2), "--media-role=event", path])
    }

    function play(nameOrPath: string): void {
        if (!nameOrPath || !MatusConfig.services.sound.enabled)
            return
        if (MatusGamemodeService.active && MatusConfig.services.gamemode.muteSoundEffects)
            return
        const category = root._categoryMap[nameOrPath] || "other"
        if (!root._isCategoryAllowed(category))
            return
        if (category === "ui" && nameOrPath !== "edit-enter" && nameOrPath !== "edit-exit" && nameOrPath !== "grid-sweep-enter" && nameOrPath !== "grid-sweep-exit") {
            const now = Date.now()
            const cooldown = (nameOrPath === "key-type" || nameOrPath === "key-delete") ? 20 : 40
            if (now - root._lastUiSoundMs < cooldown)
                return
            root._lastUiSoundMs = now
        }

        if (category === "panel") {
            const now = Date.now()
            if (now - root._lastPanelSoundMs < 60)
                return
            root._lastPanelSoundMs = now
        }

        root._playUnchecked(nameOrPath, root._volumeForCategory(category))
    }

    function playUi(kind: string): void {
        root.play(kind || "ui-click")
    }

    function playKey(isDelete: bool): void {
        root.play(isDelete ? "key-delete" : "key-type")
    }

    function playKeyEdit(prevLen: int, newLen: int): int {
        root.playKey(newLen < prevLen)
        return newLen
    }

    function playPanel(isOpen: bool): void {
        root.play(isOpen ? "panel-open" : "panel-close")
    }

    function playPreview(kind: string): void {
        if (!kind || !MatusConfig.services.sound.enabled)
            return
        const category = root._categoryMap[kind] || "ui"
        root._playUnchecked(kind, root._volumeForCategory(category))
    }

    // Lazy-loaded SoundEffect pool so disabled sound effects allocate zero audio resources
    Loader {
        id: soundPoolLoader

        active: MatusConfig.services.sound.enabled && MatusOverlays.shellReady
        asynchronous: true

        sourceComponent: Item {
            id: soundPool

            readonly property var effects: ({
                    "ui-click": uiClickEffect,
                    "ui-nav": uiNavEffect,
                    "ui-toggle-on": switchOnEffect,
                    "ui-toggle-off": switchOffEffect,
                    "switch-alt-on": switchAltOnEffect,
                    "switch-alt-off": switchAltOffEffect,
                    "ui-tick": uiTickEffect,
                    "key-type": keyTypeEffect,
                    "key-delete": keyDeleteEffect,
                    "edit-enter": editEnterEffect,
                    "edit-exit": editExitEffect,
                    "grid-sweep-enter": gridSweepEnterEffect,
                    "grid-sweep-exit": gridSweepExitEffect,
                    "widget-select": widgetSelectEffect,
                    "widget-snap": widgetSnapEffect,
                    "panel-open": panelOpenEffect,
                    "panel-close": panelCloseEffect,
                    "overview-open": overviewOpenEffect,
                    "overview-close": overviewCloseEffect,
                    "lockscreen": lockscreenEffect,
                    "unlockscreen": unlockscreenEffect,
                    "charging-started": chargingStartedEffect,
                    "low-battery": lowBatteryEffect,
                    "complete": completeEffect,
                    "alarm": alarmClockElapsedEffect,
                    "alarm-clock-elapsed": alarmClockElapsedEffect,
                    "camera-shutter": cameraShutterEffect,
                    "screen-capture": cameraShutterEffect,
                    "screenshot": cameraShutterEffect,
                    "color-picker": dialogInformationEffect,
                    "pick-color": dialogInformationEffect,
                    "dialog-information": dialogInformationEffect,
                    "info": dialogInformationEffect,
                    "recording-start": messageNewInstantEffect,
                    "record-start": messageNewInstantEffect,
                    "notification": messageNewInstantEffect,
                    "message": messageNewInstantEffect,
                    "message-new-instant": messageNewInstantEffect,
                    "recording-stop": messageEffect,
                    "record-stop": messageEffect,
                    "dialog-warning": dialogWarningEffect,
                    "warning": dialogWarningEffect,
                    "alert": dialogWarningEffect,
                    "dialog-error": dialogWarningEffect,
                    "error": dialogWarningEffect,
                    "bell": bellEffect,
                    "trash-empty": trashEmptyEffect,
                    "device-added": deviceAddedEffect,
                    "device-removed": deviceRemovedEffect,
                    "power-unplug": deviceRemovedEffect
                })

            MediaDevices {
                id: mediaDevices
            }

            SoundVoicePool {
                id: uiClickEffect

                mediaDevices: mediaDevices
                source: Qt.resolvedUrl("../assets/sounds/ui_click.wav")
            }

            SoundEffect {
                id: uiNavEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/ui_nav.wav")
            }

            SoundVoicePool {
                id: uiTickEffect

                mediaDevices: mediaDevices
                source: Qt.resolvedUrl("../assets/sounds/ui_tick.wav")
            }

            SoundVoicePool {
                id: keyTypeEffect

                mediaDevices: mediaDevices
                source: Qt.resolvedUrl("../assets/sounds/key_type.wav")
            }

            SoundVoicePool {
                id: keyDeleteEffect

                mediaDevices: mediaDevices
                source: Qt.resolvedUrl("../assets/sounds/key_delete.wav")
            }

            SoundEffect {
                id: editEnterEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/edit_enter.wav")
            }

            SoundEffect {
                id: editExitEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/edit_exit.wav")
            }

            SoundEffect {
                id: gridSweepEnterEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/grid_sweep_enter.wav")
            }

            SoundEffect {
                id: gridSweepExitEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/grid_sweep_exit.wav")
            }

            SoundEffect {
                id: widgetSelectEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/widget_select.wav")
            }

            SoundEffect {
                id: widgetSnapEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/widget_snap.wav")
            }

            SoundEffect {
                id: switchOnEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/switch_on.wav")
            }

            SoundEffect {
                id: switchOffEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/switch_off.wav")
            }

            SoundEffect {
                id: switchAltOnEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/switch_alt_on.wav")
            }

            SoundEffect {
                id: switchAltOffEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/switch_alt_off.wav")
            }

            SoundEffect {
                id: panelOpenEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/panel_open.wav")
            }

            SoundEffect {
                id: panelCloseEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/panel_close.wav")
            }

            SoundEffect {
                id: overviewOpenEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/overview_open.wav")
            }

            SoundEffect {
                id: overviewCloseEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/overview_close.wav")
            }

            SoundEffect {
                id: lockscreenEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/lockscreen.wav")
            }

            SoundEffect {
                id: unlockscreenEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/unlockscreen.wav")
            }

            SoundEffect {
                id: chargingStartedEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/ChargingStarted.wav")
            }

            SoundEffect {
                id: lowBatteryEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/LowBattery.wav")
            }

            SoundEffect {
                id: completeEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/complete.wav")
            }

            SoundEffect {
                id: alarmClockElapsedEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/alarm_clock_elapsed.wav")
            }

            SoundEffect {
                id: cameraShutterEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/camera_shutter.wav")
            }

            SoundEffect {
                id: dialogInformationEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/dialog_information.wav")
            }

            SoundEffect {
                id: messageNewInstantEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/message_new_instant.wav")
            }

            SoundEffect {
                id: messageEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/message.wav")
            }

            SoundEffect {
                id: dialogWarningEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/dialog_warning.wav")
            }

            SoundEffect {
                id: bellEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/bell.wav")
            }

            SoundEffect {
                id: trashEmptyEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/trash_empty.wav")
            }

            SoundEffect {
                id: deviceAddedEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/device_added.wav")
            }

            SoundEffect {
                id: deviceRemovedEffect

                audioDevice: mediaDevices.defaultAudioOutput
                source: Qt.resolvedUrl("../assets/sounds/device_removed.wav")
            }
        }
    }

    // Lazy pw-play presence probe, triggered only if the fallback path is used
    Process {
        id: pwPlayCheck

        command: ["sh", "-c", "command -v pw-play"]
        onExited: function (exitCode, exitStatus) {
            if (exitCode !== 0)
                MatusLogger.warn("Snd", "pw-play not found — fallback sound effects will not play")
        }
    }

    component SoundVoicePool: Item {
        id: pool

        required property url source
        required property MediaDevices mediaDevices
        property int _cursor: 0
        readonly property list<SoundEffect> _voices: [v0, v1]

        function playWithVolume(vol: real): void {
            const n = pool._voices.length
            for (let i = 0; i < n; i++) {
                const idx = (pool._cursor + i) % n
                const v = pool._voices[idx]
                if (v.status === SoundEffect.Ready && !v.playing) {
                    pool._cursor = (idx + 1) % n
                    v.volume = vol
                    v.play()
                    return
                }
            }
            const fallback = pool._voices[pool._cursor]
            pool._cursor = (pool._cursor + 1) % n
            if (fallback.status === SoundEffect.Ready) {
                fallback.volume = vol
                fallback.play()
            }
        }

        SoundEffect {
            id: v0

            audioDevice: pool.mediaDevices.defaultAudioOutput
            source: pool.source
        }

        SoundEffect {
            id: v1

            audioDevice: pool.mediaDevices.defaultAudioOutput
            source: pool.source
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Modules.AreaPicker

Item {
    id: root

    enum Mode {
        Region,
        Window,
        Fullscreen
    }

    property int currentMode: ScreenRecorder.Mode.Region
    property bool isOpen: false
    property bool closing: false

    property bool _initialized: false

    function openMode(mode: int): void {
        if (MatusRecorderService.isRecording) {
            MatusRecorderService.stopRecording()
            return
        }

        root._initialized = true
        closeFadeTimer.stop()
        root.closing = false
        root.currentMode = mode
        if (root.isOpen)
            root.isOpen = false
        root.isOpen = true
        if (mode === ScreenRecorder.Mode.Window)
            Hyprland.refreshToplevels()
        MatusLogger.log("Rec", "Opening area picker for recording (mode " + mode + ")")
    }

    function close(): void {
        if (root.closing)
            return
        root.closing = true
        closeFadeTimer.restart()
    }

    function closeInstant(): void {
        closeFadeTimer.stop()
        root.closing = false
        root.isOpen = false
        root._initialized = false
    }

    function _confirmSelection(screenItem, monitorName: string, cropX: int, cropY: int, cropWidth: int, cropHeight: int, globalX: int, globalY: int, win): void {
        root.closeInstant()

        if (root.currentMode === ScreenRecorder.Mode.Fullscreen) {
            MatusRecorderService.startFullscreen(monitorName)
        } else if (root.currentMode === ScreenRecorder.Mode.Window && win) {
            MatusRecorderService.startWindow(monitorName, win.at[0], win.at[1], win.size[0], win.size[1])
        } else {
            // Convert device-pixel crop dimensions back to logical units for gsr -region
            const mon = Hyprland.monitorFor(screenItem)
            const scale = (mon && mon.scale) ? mon.scale : 1
            MatusRecorderService.startRegion(monitorName, globalX, globalY, cropWidth / scale, cropHeight / scale)
        }
    }

    Timer {
        id: closeFadeTimer

        interval: MatusMotion.durationFastEffects + 50
        onTriggered: {
            root.closing = false
            root.isOpen = false
            root._initialized = false
        }
    }

    Connections {
        function onRecordRequested(mode) {
            root.openMode(mode)
        }

        function onSnipRequested(mode) {
            if (!root.isOpen)
                return
            root.closeInstant()
        }

        function onPickColor() {
            if (!root.isOpen)
                return
            root.closeInstant()
        }

        function onOcrRequested() {
            if (!root.isOpen)
                return
            root.closeInstant()
        }

        function onRecordFullscreenNow() {
            MatusRecorderService.startFullscreenNow()
        }

        target: MatusOverlays
    }

    Connections {
        function onSleepRequested() {
            root.closeInstant()
        }

        function onLockRequested() {
            root.closeInstant()
        }

        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff)
                root.closeInstant()
        }

        target: MatusIdleService
    }

    // Per-screen live overlays
    Variants {
        model: root._initialized ? Quickshell.screens : []

        AreaPickerOverlay {
            required property var modelData

            screen: modelData
            host: root
            freezeFrame: false
            activeTool: MatusOverlays.AreaTool.Record
            windowNamespace: "matushell:snip"
            onCancelled: root.close()
            onConfirmed: function (screenItem, monitorName, cropX, cropY, cropWidth, cropHeight, globalX, globalY, win) {
                root._confirmSelection(screenItem, monitorName, cropX, cropY, cropWidth, cropHeight, globalX, globalY, win)
            }
        }
    }
}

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
        Fullscreen,
        FullscreenNow
    }

    readonly property string snipDir: (Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR") : "/tmp") + "/matushell/snip"
    readonly property string cropPath: root.snipDir + "/crop.png"
    readonly property alias isOpen: root.snipOpen
    property int currentMode: ScreenSnip.Mode.Region
    property bool snipOpen: false
    property bool closing: false

    property bool _initialized: false
    property var _lastSnipScreen: null
    property bool _previewOpen: false
    property int _snipEpoch: 0
    property int _snipWidth: 0
    property int _snipHeight: 0

    function openMode(mode: int): void {
        root._initialized = true
        closeFadeTimer.stop()
        root.closing = false
        root.currentMode = mode
        if (root.snipOpen) {
            // Re-arm when reopening mid close fade
            root.snipOpen = false
        }
        root.snipOpen = true
        MatusDaemonService.send("snip_arm", {})
        if (mode === ScreenSnip.Mode.Window)
            Hyprland.refreshToplevels()
        MatusLogger.log("Snip", "Opening snipper (mode " + mode + ")")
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
        root.snipOpen = false
        root._initialized = false
    }

    function _confirmSnip(screenItem, monitorName: string, cropX: int, cropY: int, cropWidth: int, cropHeight: int): void {
        root._lastSnipScreen = screenItem
        MatusLogger.log("Snip", "Capturing " + monitorName + " " + cropWidth + "x" + cropHeight + "+" + cropX + "+" + cropY)
        MatusSoundService.play("screen-capture")
        // Send before closeInstant so the frozen crop reads the held frame
        MatusDaemonService.send("snip_region", {
            "monitor": monitorName,
            "x": cropX,
            "y": cropY,
            "width": cropWidth,
            "height": cropHeight,
            "frozen": true
        })
        root.closeInstant()
    }

    function _dismissPreview(): void {
        root._previewOpen = false
    }

    function _snipFullscreenDirect(): void {
        if (root.snipOpen) {
            root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        let targetScreen = null
        let monName = ""

        const focusedMon = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : null
        if (focusedMon) {
            monName = focusedMon.name
            for (let i = 0; i < Quickshell.screens.length; i++) {
                const s = Quickshell.screens[i]
                const m = Hyprland.monitorFor(s)
                if (m && m.name === monName) {
                    targetScreen = s
                    break
                }
            }
        }

        if (!targetScreen && Quickshell.screens.length > 0) {
            targetScreen = Quickshell.screens[0]
            const m = Hyprland.monitorFor(targetScreen)
            monName = m ? m.name : (targetScreen.name || "")
        }

        root._lastSnipScreen = targetScreen
        root._initialized = true
        MatusLogger.log("Snip", "Immediate fullscreen capture on " + monName)
        MatusSoundService.play("screen-capture")
        MatusDaemonService.send("snip_fullscreen", {
            "monitor": monName
        })
    }

    function _saveSnip(): void {
        const saveDir = Quickshell.env("HOME") + "/Pictures/Screenshots";
        const fileName = "screenshot-" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH.mm.ss") + ".png"
        const savedPath = saveDir + "/" + fileName
        MatusDaemonService.send("snip_finish", {
            "mode": "save",
            "srcPath": root.cropPath,
            "destPath": savedPath,
            "fileName": fileName
        })
        saveDismissTimer.restart()
    }

    function _editSnip(): void {
        Quickshell.execDetached(["swappy", "-f", root.cropPath])
        root._previewOpen = false
    }

    on_PreviewOpenChanged: {
        if (root._previewOpen)
            thumbnailLoader.active = true
    }

    Timer {
        id: closeFadeTimer

        interval: MatusMotion.durationFastEffects + 50
        onTriggered: {
            root.closing = false
            root.snipOpen = false
            root._initialized = false
            MatusDaemonService.send("snip_disarm", {})
        }
    }

    Timer {
        id: saveDismissTimer

        interval: MatusMotion.durationDefaultSpatial + 50
        onTriggered: root._previewOpen = false
    }

    Connections {
        function onSnipRequested(mode) {
            if (mode === ScreenSnip.Mode.FullscreenNow)
                root._snipFullscreenDirect()
            else
                root.openMode(mode)
        }

        function onRecordRequested(mode) {
            if (!root.snipOpen)
                return
            root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        function onPickColor() {
            if (!root.snipOpen)
                return
            // Skip disarm: ColorPicker.open() re-arms immediately and handler order is undefined
            root.closeInstant()
        }

        function onOcrRequested() {
            if (!root.snipOpen)
                return
            // Skip disarm: ScreenOcr.openMode() re-arms immediately and handler order is undefined
            root.closeInstant()
        }

        target: MatusOverlays
    }

    Connections {
        function onMessageReceived(type, data) {
            if (type !== "snip_done" || !data)
                return
            root._snipEpoch++
            root._snipWidth = data.width || 0
            root._snipHeight = data.height || 0
            root._previewOpen = true
            // Release other monitors' holds unless a fast re-trigger re-armed
            if (!root.snipOpen)
                MatusDaemonService.send("snip_disarm", {})
        }

        target: MatusDaemonService
    }

    Connections {
        function onSleepRequested() {
            root.closeInstant()
            root._previewOpen = false
            MatusDaemonService.send("snip_disarm", {})
        }

        function onLockRequested() {
            root.closeInstant()
            root._previewOpen = false
            MatusDaemonService.send("snip_disarm", {})
        }

        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff) {
                root.closeInstant()
                root._previewOpen = false
                MatusDaemonService.send("snip_disarm", {})
            }
        }

        target: MatusIdleService
    }

    // Destroy-on-close preview thumbnail
    LazyLoader {
        id: thumbnailLoader

        active: false

        SnipThumbnail {
            previewOpen: root._previewOpen
            snipEpoch: root._snipEpoch
            snipWidth: root._snipWidth
            snipHeight: root._snipHeight
            cropPath: root.cropPath
            screen: root._lastSnipScreen

            onSaveRequested: root._saveSnip()
            onEditRequested: root._editSnip()
            onDismissRequested: root._dismissPreview()
            onCloseFinished: thumbnailLoader.active = false
        }
    }

    // Per-screen freeze-frame overlays
    Variants {
        model: root._initialized ? Quickshell.screens : []

        AreaPickerOverlay {
            required property var modelData

            screen: modelData
            host: root
            freezeFrame: true
            activeTool: MatusOverlays.AreaTool.Screenshot
            windowNamespace: "matushell:snip"
            onCancelled: root.close()
            onConfirmed: function (screenItem, monitorName, cropX, cropY, cropWidth, cropHeight) {
                root._confirmSnip(screenItem, monitorName, cropX, cropY, cropWidth, cropHeight)
            }
        }
    }
}

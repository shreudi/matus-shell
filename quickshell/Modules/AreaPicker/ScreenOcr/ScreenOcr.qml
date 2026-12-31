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

    readonly property alias isOpen: root.ocrOpen
    property int currentMode: ScreenOcr.Mode.Region
    property bool ocrOpen: false
    property bool closing: false

    property bool _initialized: false

    function openMode(mode: int): void {
        root._initialized = true
        closeFadeTimer.stop()
        root.closing = false
        root.currentMode = mode
        if (root.ocrOpen) {
            // Re-arm when reopening mid close fade
            root.ocrOpen = false
        }
        root.ocrOpen = true
        MatusDaemonService.send("snip_arm", {})
        if (mode === ScreenOcr.Mode.Window)
            Hyprland.refreshToplevels()
        MatusLogger.log("Ocr", "Opening text capture (mode " + mode + ")")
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
        root.ocrOpen = false
        root._initialized = false
    }

    function _confirmOcr(screenItem, monitorName: string, cropX: int, cropY: int, cropWidth: int, cropHeight: int): void {
        const isFullscreen = root.currentMode === ScreenOcr.Mode.Fullscreen
        MatusLogger.log("Ocr", "Capturing text on " + monitorName + (isFullscreen ? " (fullscreen)" : (" " + cropWidth + "x" + cropHeight + "+" + cropX + "+" + cropY)))
        MatusSoundService.play("screen-capture")
        // Send before closeInstant so the frozen crop reads the held frame
        MatusDaemonService.send("snip_ocr", {
            "monitor": monitorName,
            "x": cropX,
            "y": cropY,
            "width": cropWidth,
            "height": cropHeight,
            "fullscreen": isFullscreen,
            "frozen": true
        })
        root.closeInstant()
    }

    Timer {
        id: closeFadeTimer

        interval: MatusMotion.durationFastEffects + 50
        onTriggered: {
            root.closing = false
            root.ocrOpen = false
            root._initialized = false
            MatusDaemonService.send("snip_disarm", {})
        }
    }

    Connections {
        function onOcrRequested(mode) {
            root.openMode(mode)
        }

        function onSnipRequested(mode) {
            if (!root.ocrOpen)
                return
            // Skip disarm: ScreenSnip.openMode() re-arms immediately
            root.closeInstant()
        }

        function onPickColor() {
            if (!root.ocrOpen)
                return
            // Skip disarm: ColorPicker.open() re-arms immediately
            root.closeInstant()
        }

        function onRecordRequested(mode) {
            if (!root.ocrOpen)
                return
            root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        target: MatusOverlays
    }

    Connections {
        function onMessageReceived(type, data) {
            if (type !== "ocr_done" || !data)
                return
            if (!data.ok) {
                MatusNotificationService.sendNotification("dialog-error", "Text capture failed", data.error || "OCR failed", true, "ScreenOcr", 6000)
            } else if (data.empty) {
                MatusNotificationService.sendNotification("edit-find", "No text detected", "", false, "ScreenOcr", 4000)
            } else {
                MatusNotificationService.sendNotification("edit-copy", "Text copied", data.text || "", false, "ScreenOcr", 5000)
            }
            // Release other monitors' holds unless a fast re-trigger re-armed
            if (!root.ocrOpen)
                MatusDaemonService.send("snip_disarm", {})
        }

        target: MatusDaemonService
    }

    Connections {
        function onSleepRequested() {
            root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        function onLockRequested() {
            root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff) {
                root.closeInstant()
                MatusDaemonService.send("snip_disarm", {})
            }
        }

        target: MatusIdleService
    }

    // Per-screen freeze-frame overlays
    Variants {
        model: root._initialized ? Quickshell.screens : []

        AreaPickerOverlay {
            required property var modelData

            screen: modelData
            host: root
            freezeFrame: true
            activeTool: MatusOverlays.AreaTool.CaptureText
            windowNamespace: "matushell:snip"
            onCancelled: root.close()
            onConfirmed: function (screenItem, monitorName, cropX, cropY, cropWidth, cropHeight) {
                root._confirmOcr(screenItem, monitorName, cropX, cropY, cropWidth, cropHeight)
            }
        }
    }
}

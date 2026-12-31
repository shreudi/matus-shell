pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services

Item {
    id: root

    readonly property alias isOpen: root.pickerOpen
    property bool pickerOpen: false
    property bool closing: false

    property bool _initialized: false

    function open(): void {
        closeFadeTimer.stop()
        root.closing = false
        root._initialized = true
        if (root.pickerOpen)
            root.pickerOpen = false

        root.pickerOpen = true
        // Hold the frames pick_color samples from during this session
        MatusDaemonService.send("snip_arm", {})
        MatusLogger.log("Pick", "Opening color picker")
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
        root.pickerOpen = false
        root._initialized = false
    }

    function _confirmPick(screenItem, monitorName: string, pixelX: int, pixelY: int): void {
        MatusLogger.log("Pick", "Sampling color on " + monitorName + " at (" + pixelX + ", " + pixelY + ")")
        MatusSoundService.play("color-picker")
        // Send before closeInstant so the frozen sample matches the loupe pixel
        MatusDaemonService.send("pick_color", {
            "monitor": monitorName,
            "x": pixelX,
            "y": pixelY,
            "copy": true,
            "frozen": true
        })
        root.closeInstant()
    }

    Timer {
        id: closeFadeTimer

        interval: MatusMotion.durationFastEffects + 50
        onTriggered: {
            root.closing = false
            root.pickerOpen = false
            root._initialized = false
            MatusDaemonService.send("snip_disarm", {})
        }
    }

    Connections {
        function onPickColor() {
            root.open()
        }

        function onSnipRequested() {
            if (root.pickerOpen)
                root.closeInstant()
        }

        function onOcrRequested() {
            if (root.pickerOpen)
                root.closeInstant()
        }

        function onRecordRequested() {
            if (root.pickerOpen)
                root.closeInstant()
            MatusDaemonService.send("snip_disarm", {})
        }

        target: MatusOverlays
    }

    Connections {
        function onMessageReceived(type, data) {
            if (type !== "color_picked" || !data)
                return
            const hex = data.hex || ""
            MatusLogger.log("Pick", "Color picked: " + hex)
            MatusOverlays.showTextOsd("palette", "Copied " + hex)
            // Release other monitors' holds unless a fast re-pick re-armed
            if (!root.pickerOpen)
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

    // Per-screen color picker overlays
    Variants {
        model: root._initialized ? Quickshell.screens : []

        ColorPickerOverlay {
            required property var modelData

            screen: modelData
            host: root
            onCancelled: root.close()
            onConfirmed: function (screenItem, monitorName, pixelX, pixelY) {
                root._confirmPick(screenItem, monitorName, pixelX, pixelY)
            }
        }
    }
}

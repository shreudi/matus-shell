pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Hyprland cursor, mouse, touchpad, and keyboard settings backed by the Go daemon.
Item {
    id: root

    property bool supported: false
    property bool overrideActive: false
    property bool hasTouchpad: false
    property bool hasOverrides: false
    property bool loading: false
    property bool loadingThemes: false
    property string error: ""
    property var cursor: ({
            theme: "",
            size: 24,
            inactiveTimeout: 0
        })
    property var mouse: ({
            sensitivity: 0.0,
            accelProfile: "",
            naturalScroll: false,
            leftHanded: false
        })
    property var touchpad: ({
            tapToClick: true,
            naturalScroll: true,
            disableWhileTyping: true,
            scrollFactor: 1.0
        })
    property var keyboard: ({
            layouts: ["us"],
            switchOption: "",
            repeatDelay: 250,
            repeatRate: 35,
            numlockByDefault: false
        })
    property var cursorThemes: []
    property var xkbLayouts: []

    property var _pendingPatch: ({})
    property int _reqCounter: 0
    property bool _themesLoaded: false
    property bool _layoutsLoaded: false

    function refresh(): void {
        root.loading = true
        root.error = ""
        if (!MatusDaemonService.send("get_input")) {
            root.loading = false
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function loadCursorThemes(force: bool): void {
        if (!force && root._themesLoaded && root.cursorThemes.length > 0)
            return
        root.loadingThemes = true
        if (!MatusDaemonService.send("get_cursor_themes"))
            root.loadingThemes = false
    }

    function loadXkbLayouts(force: bool): void {
        if (!force && root._layoutsLoaded && root.xkbLayouts.length > 0)
            return
        MatusDaemonService.send("get_xkb_layouts")
    }

    function applyCursor(patch: var, immediate: bool): void {
        if (!patch)
            return
        root.cursor = Object.assign({}, root.cursor, patch)
        root._queuePatch("cursor", patch, immediate === true)
    }

    function applyMouse(patch: var, immediate: bool): void {
        if (!patch)
            return
        root.mouse = Object.assign({}, root.mouse, patch)
        root._queuePatch("mouse", patch, immediate === true)
    }

    function applyTouchpad(patch: var, immediate: bool): void {
        if (!patch)
            return
        root.touchpad = Object.assign({}, root.touchpad, patch)
        root._queuePatch("touchpad", patch, immediate === true)
    }

    function applyKeyboard(patch: var, immediate: bool): void {
        if (!patch)
            return
        root.keyboard = Object.assign({}, root.keyboard, patch)
        root._queuePatch("keyboard", patch, immediate === true)
    }

    function resetToDefaults(): void {
        applyTimer.stop()
        root._pendingPatch = ({})
        root.error = ""
        const reqId = root._nextReqId()
        MatusLogger.log("Input", "Resetting input settings to defaults")
        if (!MatusDaemonService.send("reset_input", {
            "req_id": reqId
        })) {
            root.error = "Unable to reach the Matushell daemon."
        }
    }

    function themeById(id: string): var {
        if (!id)
            return null
        const themes = root.cursorThemes || []
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].id === id)
                return themes[i]
        }
        return null
    }

    function layoutName(code: string): string {
        if (!code)
            return ""
        const layouts = root.xkbLayouts || []
        for (let i = 0; i < layouts.length; i++) {
            if (layouts[i].code === code)
                return layouts[i].name || code
        }
        return code.toUpperCase()
    }

    function _nextReqId(): string {
        root._reqCounter += 1
        return "input-" + root._reqCounter
    }

    function _queuePatch(section: string, patch: var, immediate: bool): void {
        const next = Object.assign({}, root._pendingPatch)
        next[section] = Object.assign({}, next[section] || ({}), patch)
        root._pendingPatch = next
        if (immediate) {
            applyTimer.stop()
            root._flushPatch()
        } else {
            applyTimer.restart()
        }
    }

    function _flushPatch(): void {
        const pending = root._pendingPatch
        const keys = Object.keys(pending)
        if (keys.length === 0)
            return
        root._pendingPatch = ({})
        const payload = Object.assign({
            "req_id": root._nextReqId()
        }, pending)
        root.error = ""
        if (!MatusDaemonService.send("apply_input", payload))
            root.error = "Unable to reach the Matushell daemon."
    }

    function _applyState(data: var): void {
        if (!data)
            return
        root.supported = data.supported ?? false
        root.overrideActive = data.overrideActive ?? false
        root.hasTouchpad = data.hasTouchpad ?? false
        root.hasOverrides = data.hasOverrides ?? false
        if (data.cursor)
            root.cursor = data.cursor
        if (data.mouse)
            root.mouse = data.mouse
        if (data.touchpad)
            root.touchpad = data.touchpad
        if (data.keyboard)
            root.keyboard = data.keyboard
        root.loading = false
        root.error = ""
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("input", function (data) {
            root._applyState(data)
        })
        MatusDaemonService.subscribe("cursor_themes", function (data) {
            root.cursorThemes = (data && data.themes) ? data.themes : []
            root._themesLoaded = true
            root.loadingThemes = false
        })
        MatusDaemonService.subscribe("xkb_layouts", function (data) {
            root.xkbLayouts = (data && data.layouts) ? data.layouts : []
            root._layoutsLoaded = true
        })
        MatusDaemonService.subscribeConnected(function () {
            root.refresh()
        })
    }

    Timer {
        id: applyTimer

        interval: 100
        repeat: false
        onTriggered: root._flushPatch()
    }
}

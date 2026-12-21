pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services

Singleton {
    id: root

    // Desktop menu state
    property bool desktopMenuOpen: false
    property bool desktopMenuClosing: false
    property string desktopMenuScreen: ""
    property real desktopMenuX: 0
    property real desktopMenuY: 0

    // Edit mode state
    property bool active: false
    property string monitor: ""
    property int targetWorkspaceId: 0
    property real progress: _stageAnimated ? 1.0 : 0.0
    property real reveal: _stageAnimated ? 1.0 : 0.0
    property bool drawerOpen: false
    property real drawerProgress: drawerOpen ? 1.0 : 0.0
    property string drawerSection: "widgets"
    property bool widgetMenuOpen: false
    property string widgetMenuTarget: ""
    // Menu and config panel are mutually exclusive; rect is the target widget's scene box.
    property bool widgetMenuConfigOpen: false
    property var widgetMenuRect: null
    property string selectedWidget: ""
    // Live wrapper instance (free-positioning cards share one registryId).
    property var selectedItem: null
    property bool confirmOpen: false

    // Undo/redo (closure stacks, reassigned-only)
    property var undoStack: []
    property var redoStack: []

    readonly property bool presented: active || _animatingOut || _closingHold
    // Drop edit-mode surfaces to Bottom while yad (normal Hyprland window) is open
    readonly property bool suppressedForPicker: presented && MatusYadService.picking
    readonly property real cardRadius: Math.round(24 * Theming.radiusMultiplier)
    readonly property bool showBar: active && (drawerSection === "bar" || drawerSection === "style")
    readonly property bool showDock: active && (drawerSection === "dock" || drawerSection === "style")
    readonly property bool canUndo: undoStack.length > 0 && !_replaying
    readonly property bool canRedo: redoStack.length > 0 && !_replaying
    readonly property bool selectionActive: selectedWidget !== ""
    readonly property bool focusBounceActive: _focusBounceActive
    readonly property real currentCardX: viewport ? EditModeLogic.cardX(viewport, drawerProgress) : 0
    readonly property var currentTransform: (presented && viewport) ? EditModeLogic.atProgress(viewport, progress, drawerProgress) : ({
            scale: 1.0,
            x: 0.0,
            y: 0.0
        })

    // Edit-mode card geometry for the primary screen.
    readonly property var viewport: {
        var screen = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        if (!screen)
            return null
        return EditModeLogic.viewportGeometry({
            screenWidth: screen.width,
            screenHeight: screen.height,
            insetTop: 0,
            insetBottom: 0,
            insetLeft: 0,
            insetRight: 0,
            toolbarBand: Math.round(54 * Theming.paddingMultiplier),
            drawerWidth: Math.round(420 * Theming.paddingMultiplier),
            drawerGap: Math.round(12 * Theming.paddingMultiplier),
            margin: Math.round(16 * Theming.paddingMultiplier),
            flushDrawer: true
        })
    }

    property bool _stageAnimated: false
    property bool _openPending: false
    property bool _focusHeld: false
    property bool _closingHold: false
    property bool _focusBounceActive: false
    property int _bounceTempWs: 0
    property int _bounceReturnWs: 0
    property string _bounceMonitor: ""
    property var _staleSpecialFocus: ({})
    property bool _replaying: false
    property var _batch: null

    readonly property bool _animatingOut: progressAnim.running || revealAnim.running || Math.abs(progress) > 0.001 || Math.abs(reveal) > 0.001
    readonly property bool _settlingClose: !active && !_animatingOut && _closingHold

    signal cancelConfirmRequested

    function cardCornerRadiusForScale(scaleVal) {
        if (!root.presented || root.progress <= 0.001)
            return 0
        return root.cardRadius * root.progress / Math.max(0.1, scaleVal)
    }

    // Desktop menu state

    function openDesktopMenu(screenName, x, y) {
        if (root.active || root._openPending)
            return
        root.desktopMenuClosing = false
        root.desktopMenuScreen = screenName
        root.desktopMenuX = x
        root.desktopMenuY = y
        root.desktopMenuOpen = true
        MatusSoundService.playUi("widget-select")
        MatusLogger.log("Edit", "Desktop menu opened on " + screenName)
    }

    function closeDesktopMenu() {
        if (!root.desktopMenuOpen || root.desktopMenuClosing)
            return
        root.desktopMenuClosing = true
    }

    function finishDesktopMenuClose() {
        root.desktopMenuClosing = false
        root.desktopMenuOpen = false
    }

    function _setStaleSpecial(monName, val) {
        if (!monName)
            return
        var next = Object.assign({}, root._staleSpecialFocus)
        next[monName] = val
        root._staleSpecialFocus = next
    }

    function _monitorActiveWsHasWindows(monName) {
        var mData = Hyprland.monitors.values.find(function (m) {
            return m.name === monName
        })
        if (!mData || !mData.activeWorkspace)
            return false
        var curWs = mData.activeWorkspace.id
        if (mData.activeWorkspace.toplevels && mData.activeWorkspace.toplevels.values && mData.activeWorkspace.toplevels.values.length > 0)
            return true
        var toplevels = Hyprland.toplevels.values
        for (var i = 0; i < toplevels.length; i++) {
            var win = toplevels[i]
            if (win && win.workspace && win.workspace.id === curWs)
                return true
        }
        return false
    }

    function _completeFocusBounce() {
        if (!root._focusBounceActive || root._bounceReturnWs <= 0)
            return
        bounceFallbackTimer.stop()
        var retWs = root._bounceReturnWs
        var mon = root._bounceMonitor
        root._bounceTempWs = 0
        root._setStaleSpecial(mon, false)
        if (mon !== "")
            Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + mon + "\" })")
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + retWs + "\" })")
        entryDelayTimer.restart()
    }

    // Move monitor to an empty workspace before entering edit mode.
    // Returns true when a workspace switch or focus-clear bounce was dispatched.
    function _prepareWorkspace(monName) {
        if (!monName) {
            root.targetWorkspaceId = 0
            return false
        }
        var mData = Hyprland.monitors.values.find(function (m) {
            return m.name === monName
        })
        if (!mData || !mData.activeWorkspace) {
            root.targetWorkspaceId = 0
            return false
        }
        var switched = false
        var hadSpecialOpen = false
        var ipcSpecial = mData.lastIpcObject ? mData.lastIpcObject.specialWorkspace : null
        var specialWs = (ipcSpecial && ipcSpecial.name) ? ipcSpecial : mData.specialWorkspace
        if (specialWs && specialWs.name !== "" && specialWs.id !== 0) {
            var specName = specialWs.name || ""
            var cleanSpec = specName.startsWith("special:") ? specName.substring(8) : specName
            if (!cleanSpec)
                cleanSpec = "special"
            Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
            Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"" + cleanSpec + "\")")
            switched = true
            hadSpecialOpen = true
        }
        var curWs = mData.activeWorkspace.id > 0 ? mData.activeWorkspace.id : 1
        var hasWindows = (mData.activeWorkspace.toplevels && mData.activeWorkspace.toplevels.values) ? mData.activeWorkspace.toplevels.values.length > 0 : false
        var toplevels = Hyprland.toplevels.values
        if (!hasWindows) {
            for (var i = 0; i < toplevels.length; i++) {
                var win = toplevels[i]
                if (win && win.workspace && win.workspace.id === curWs) {
                    hasWindows = true
                    break
                }
            }
        }
        var activeTop = ToplevelManager.activeToplevel
        var activeTopBusy = activeTop !== null && activeTop.activated === true
        if (!hasWindows && curWs < MatusLockService.workspaceIdSentinel) {
            root.targetWorkspaceId = curWs
            // Closing a special workspace onto an empty one leaves Hyprland focus stale;
            // bounce through an unoccupied workspace to clear it.
            var needFocusClear = hadSpecialOpen || (root._staleSpecialFocus[monName] === true) || activeTopBusy
            if (needFocusClear) {
                var bounceMap = MatusLockService.allocateEmptyWorkspaces({
                    "monitors": [
                        {
                            "name": monName,
                            "activeWorkspaceId": curWs,
                            "index": 0
                        }
                    ],
                    "windowList": toplevels,
                    "allMonitors": Hyprland.monitors.values
                })
                var tempWs = bounceMap[monName] || (curWs + 1)
                root._focusBounceActive = true
                root._bounceTempWs = tempWs
                root._bounceReturnWs = curWs
                root._bounceMonitor = monName
                Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
                Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + tempWs + "\" })")
                bounceFallbackTimer.restart()
                return true
            }
            return switched
        }
        var emptyMap = MatusLockService.allocateEmptyWorkspaces({
            "monitors": [
                {
                    "name": monName,
                    "activeWorkspaceId": curWs,
                    "index": 0
                }
            ],
            "windowList": toplevels,
            "allMonitors": Hyprland.monitors.values
        })
        var emptyWs = emptyMap[monName] || (curWs + 1)
        root.targetWorkspaceId = emptyWs
        root._setStaleSpecial(monName, false)
        Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monName + "\" })")
        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + emptyWs + "\" })")
        return true
    }

    function _activateEditMode(alreadyPresented) {
        root._openPending = false
        root.drawerSection = "widgets"
        root.drawerOpen = true
        root.active = true
        MatusState.desktopWidgetEditing = false
        MatusState.desktopWidgetFocused = false
        if (alreadyPresented)
            root._stageAnimated = true
        else
            stageAnimTimer.restart()
        MatusSoundService.playUi("edit-enter")
        MatusLogger.log("Edit", "Edit mode entered on " + root.monitor)
    }

    function _anchorWorkspace(monName) {
        var ws = null
        if (root.targetWorkspaceId > 0) {
            ws = Hyprland.workspaces.values.find(function (w) {
                return w.id === root.targetWorkspaceId
            })
        }
        if ((!ws || ws.name.startsWith("special:")) && monName) {
            var m = Hyprland.monitors.values.find(function (item) {
                return item.name === monName
            })
            if (m && m.activeWorkspace && m.activeWorkspace.id > 0 && !m.activeWorkspace.name.startsWith("special:"))
                ws = m.activeWorkspace
        }
        if (!ws || ws.name.startsWith("special:")) {
            var cur = Hyprland.focusedWorkspace
            if (cur && cur.id > 0 && !cur.name.startsWith("special:"))
                ws = cur
        }
        if (ws && ws.id > 0 && !ws.name.startsWith("special:"))
            ws.activate()
    }

    function openEditMode(screenName) {
        if (root.active || root._openPending || MatusLockService.locked || MatusLockService.lockPending || MatusIdleService.screenIsOff || MatusPolkitService.isActive)
            return
        const primary = Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
        if (screenName !== undefined && screenName !== "" && primary !== "" && screenName !== primary) {
            MatusLogger.warn("Edit", "Edit mode supports primary screen only; ignoring " + screenName)
            return
        }
        const alreadyPresented = root.presented
        focusReleaseTimer.stop()
        unmapHoldTimer.stop()
        bounceFallbackTimer.stop()
        root._focusHeld = false
        root._closingHold = false
        root._focusBounceActive = false
        root._bounceTempWs = 0
        root._bounceReturnWs = 0
        root._bounceMonitor = ""
        root.finishDesktopMenuClose()
        if (MatusOverlays.activeOverlay)
            MatusOverlays.activeOverlay.close()
        if (MatusOverlays.drawersContent)
            MatusOverlays.drawersContent.closeLauncher()
        root.monitor = primary
        if (!alreadyPresented && root._prepareWorkspace(root.monitor)) {
            root._openPending = true
            if (!root._focusBounceActive)
                entryDelayTimer.restart()
            return
        }
        root._activateEditMode(alreadyPresented)
    }

    function toggleEditMode() {
        if (root.active || root._openPending)
            root.closeEditMode()
        else
            root.openEditMode("")
    }

    function closeEditMode() {
        if (root._openPending) {
            bounceFallbackTimer.stop()
            entryDelayTimer.stop()
            if (root._focusBounceActive && root._bounceReturnWs > 0) {
                if (root._bounceMonitor !== "")
                    Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + root._bounceMonitor + "\" })")
                Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + root._bounceReturnWs + "\" })")
            }
            root._focusBounceActive = false
            root._bounceTempWs = 0
            root._bounceReturnWs = 0
            root._bounceMonitor = ""
            root._openPending = false
            root.targetWorkspaceId = 0
        }
        if (!root.active)
            return
        MatusSoundService.playUi("edit-exit")
        // Anchor the empty workspace 50ms before dropping OnDemand focus and before unmap (gotchas §12).
        root._anchorWorkspace(root.monitor)
        root._focusHeld = true
        root._closingHold = true
        focusReleaseTimer.restart()
        stageAnimTimer.stop()
        root._stageAnimated = false
        root.active = false
    }

    function revealAt(centreX, spanW) {
        return EditModeLogic.revealAt(root.reveal, centreX, spanW, MatusMotion.editRevealBand)
    }

    function openCatalogue(section) {
        if (!root.active)
            return
        MatusSoundService.playUi("edit-exit")
        if (root.widgetMenuOpen)
            root.closeWidgetMenu()
        root.drawerSection = section !== "" ? section : "widgets"
        root.drawerOpen = true
    }

    // Enable a widget type, optionally at a dropped canvas position.
    function addWidget(registryId, canvasX, canvasY) {
        var node = MatusWidgetRegistry.configNode(registryId)
        if (!node)
            return
        var prevEnabled = node.enabled === true
        var itemId = MatusWidgetRegistry.itemId(registryId)
        var listKey = MatusWidgetRegistry.arrayListKey(registryId)
        if (itemId === "" && listKey !== "") {
            var existing = node[listKey] || []
            if (existing.length === 0) {
                var seed = MatusWidgetRegistry.defaultArrayEntry(registryId)
                if (!seed)
                    return
                if (canvasX !== undefined && canvasY !== undefined) {
                    seed.x = canvasX
                    seed.y = canvasY
                }
                var seeded = [seed]
                root.historyPush({
                    undo: () => {
                        node[listKey] = []
                        node.enabled = prevEnabled
                    },
                    redo: () => {
                        node[listKey] = seeded
                        node.enabled = true
                    }
                })
                node[listKey] = seeded
                node.enabled = true
                MatusLogger.log("Edit", "Added widget " + registryId)
                return
            }
            root.historyPush({
                undo: () => {
                    node.enabled = prevEnabled
                },
                redo: () => {
                    node.enabled = true
                }
            })
            node.enabled = true
            MatusLogger.log("Edit", "Added widget " + registryId)
            return
        }
        var hasPos = node.x !== undefined
        var prevX = node.x
        var prevY = node.y
        root.historyPush({
            undo: () => {
                node.enabled = prevEnabled
                if (hasPos) {
                    node.x = prevX
                    node.y = prevY
                }
            },
            redo: () => {
                node.enabled = true
                if (hasPos && canvasX !== undefined) {
                    node.x = canvasX
                    node.y = canvasY
                }
            }
        })
        node.enabled = true
        if (hasPos && canvasX !== undefined) {
            node.x = canvasX
            node.y = canvasY
        }
        MatusLogger.log("Edit", "Added widget " + registryId)
    }

    // Always appends a new custom-image entry in the given material shape.
    function addCustomImage(shape) {
        var node = MatusConfig.backgroundWidgets.customImage
        var seed = MatusWidgetRegistry.defaultArrayEntry("customImage", shape)
        if (!seed)
            return
        var prev = (node.images || []).slice()
        var prevEnabled = node.enabled === true
        var next = prev.concat([seed])
        root.historyPush({
            undo: () => {
                node.images = prev
                node.enabled = prevEnabled
            },
            redo: () => {
                node.images = next
                node.enabled = true
            }
        })
        node.images = next
        node.enabled = true
        MatusLogger.log("Edit", "Added custom image (" + seed.shape + ")")
    }

    function _patchArrayItem(node, listKey, itemId, patch) {
        var arr = (node[listKey] || []).slice()
        for (var i = 0; i < arr.length; i++) {
            if (arr[i].id === itemId)
                arr[i] = Object.assign({}, arr[i], patch)
        }
        node[listKey] = arr
    }

    // Disable a widget type (or remove a single array-backed image/sticker item).
    function removeWidget(registryId) {
        var node = MatusWidgetRegistry.configNode(registryId)
        if (!node)
            return
        var itemId = MatusWidgetRegistry.itemId(registryId)
        var listKey = MatusWidgetRegistry.arrayListKey(registryId)
        if (itemId !== "" && listKey !== "") {
            var arr = (node[listKey] || []).slice()
            var removedIdx = -1
            var removedItem = null
            for (var i = 0; i < arr.length; i++) {
                if (arr[i].id === itemId) {
                    removedIdx = i
                    removedItem = Object.assign({}, arr[i])
                    arr.splice(i, 1)
                    break
                }
            }
            if (removedIdx === -1)
                return
            root.historyPush({
                undo: () => {
                    var cur = (node[listKey] || []).slice()
                    cur.splice(Math.min(removedIdx, cur.length), 0, Object.assign({}, removedItem))
                    node[listKey] = cur
                },
                redo: () => {
                    var cur = (node[listKey] || []).slice()
                    for (var j = 0; j < cur.length; j++) {
                        if (cur[j].id === itemId) {
                            cur.splice(j, 1)
                            break
                        }
                    }
                    node[listKey] = cur
                }
            })
            node[listKey] = arr
            if (root.selectedWidget === registryId)
                root.clearSelection()
            MatusLogger.log("Edit", "Removed widget item " + registryId)
            return
        }
        if (node.enabled === undefined)
            return
        var prevEnabled = node.enabled === true
        var hasPos = node.x !== undefined
        var prevX = node.x
        var prevY = node.y
        root.historyPush({
            undo: () => {
                node.enabled = prevEnabled
                if (hasPos) {
                    node.x = prevX
                    node.y = prevY
                }
            },
            redo: () => {
                node.enabled = false
            }
        })
        node.enabled = false
        if (root.selectedWidget === registryId)
            root.clearSelection()
        MatusLogger.log("Edit", "Removed widget " + registryId)
    }

    // Undoable config patch for menu actions on a widget node or array item.
    function patchWidget(registryId, patch, undoPatch) {
        var node = MatusWidgetRegistry.configNode(registryId)
        if (!node)
            return
        var itemId = MatusWidgetRegistry.itemId(registryId)
        var listKey = MatusWidgetRegistry.arrayListKey(registryId)
        if (itemId !== "" && listKey !== "") {
            root.historyPush({
                undo: () => root._patchArrayItem(node, listKey, itemId, undoPatch),
                redo: () => root._patchArrayItem(node, listKey, itemId, patch)
            })
            root._patchArrayItem(node, listKey, itemId, patch)
            return
        }
        root.historyPush({
            undo: () => {
                for (var k in undoPatch)
                    node[k] = undoPatch[k]
            },
            redo: () => {
                for (var k2 in patch)
                    node[k2] = patch[k2]
            }
        })
        for (var key in patch)
            node[key] = patch[key]
    }

    function openWidgetMenu(targetId, rect) {
        root.widgetMenuTarget = targetId
        root.widgetMenuRect = rect
        root.widgetMenuConfigOpen = false
        root.widgetMenuOpen = true
        root.selectedWidget = targetId
    }

    function openWidgetSettings(targetId, rect) {
        root.widgetMenuTarget = targetId
        root.widgetMenuRect = rect
        root.widgetMenuOpen = true
        root.widgetMenuConfigOpen = true
        root.selectedWidget = MatusWidgetRegistry.isEnabled(targetId) ? targetId : ""
    }

    function toggleWidget(registryId) {
        if (MatusWidgetRegistry.isEnabled(registryId))
            root.removeWidget(registryId)
        else
            root.addWidget(registryId)
    }

    function removeAllWidgets() {
        var entries = MatusWidgetRegistry.entries
        root.historyBeginBatch()
        for (var i = 0; i < entries.length; i++) {
            var id = entries[i].id
            if (MatusWidgetRegistry.isEnabled(id))
                root.removeWidget(id)
        }
        root.historyEndBatch()
        MatusLogger.log("Edit", "Removed all background widgets")
    }

    function closeWidgetMenu() {
        root.widgetMenuOpen = false
        root.widgetMenuTarget = ""
        root.widgetMenuConfigOpen = false
    }

    function selectWidget(targetId) {
        if (root.selectedItem && root.selectedWidget !== targetId)
            root.selectedItem.finishNudge()
        if (root.widgetMenuOpen && root.widgetMenuTarget !== targetId)
            root.closeWidgetMenu()
        root.selectedWidget = targetId
    }

    function clearSelection() {
        var item = root.selectedItem
        root.selectedItem = null
        root.selectedWidget = ""
        MatusState.desktopWidgetFocused = false
        if (item)
            item.finishNudge()
    }

    // Arrow-key nudge routed from the chrome window; false if nothing can move.
    function nudgeSelected(key, coarse) {
        if (!root.selectedItem || !root.selectionActive)
            return false
        return root.selectedItem.nudgeForKey(key, coarse)
    }

    // Escape ladder shared by the chrome window.
    function escapePressed() {
        if (!root.active)
            return false
        if (root.confirmOpen) {
            root.cancelConfirmRequested()
            return true
        }
        var action = EditModeLogic.resolveEscape({
            widgetMenuOpen: root.widgetMenuOpen,
            drawerOpen: root.drawerOpen,
            selectionActive: root.selectionActive
        })
        if (action === "closeWidgetMenu")
            root.closeWidgetMenu()
        else if (action === "closeDrawer")
            root.drawerOpen = false
        else if (action === "clearSelection")
            root.clearSelection()
        else
            root.closeEditMode()
        return true
    }

    function historyPush(entry) {
        if (!root.active || root._replaying)
            return
        if (root._batch) {
            root._batch.entries.push(entry)
            return
        }
        root._commit(entry)
    }

    function historyBeginBatch() {
        if (!root._batch)
            root._batch = {
                entries: []
            }
    }

    function historyEndBatch() {
        if (!root._batch)
            return
        var batch = root._batch
        root._batch = null
        if (batch.entries.length === 0)
            return
        if (batch.entries.length === 1) {
            root._commit(batch.entries[0])
            return
        }
        root._commit({
            undo: () => {
                for (var i = batch.entries.length - 1; i >= 0; i--)
                    batch.entries[i].undo()
            },
            redo: () => {
                for (var i = 0; i < batch.entries.length; i++)
                    batch.entries[i].redo()
            }
        })
    }

    function undo() {
        if (!root.canUndo)
            return
        root._replaying = true
        var popped = EditModeLogic.undoPop(root.undoStack)
        root.undoStack = popped.stack
        popped.entry.undo()
        root.redoStack = EditModeLogic.undoPush(root.redoStack, popped.entry)
        root._replaying = false
    }

    function redo() {
        if (!root.canRedo)
            return
        root._replaying = true
        var popped = EditModeLogic.undoPop(root.redoStack)
        root.redoStack = popped.stack
        popped.entry.redo()
        root.undoStack = EditModeLogic.undoPush(root.undoStack, popped.entry)
        root._replaying = false
    }

    function historyClear() {
        root.undoStack = []
        root.redoStack = []
        root._batch = null
    }

    function _commit(entry) {
        root.undoStack = EditModeLogic.undoPush(root.undoStack, entry)
        root.redoStack = []
    }

    // Teardown on exit; auto-exit on session lock.
    onActiveChanged: {
        if (root.active)
            return
        stageAnimTimer.stop()
        root._stageAnimated = false
        root.closeWidgetMenu()
        root.clearSelection()
        root.drawerOpen = false
        root.drawerSection = "widgets"
        root.confirmOpen = false
        root.historyClear()
        MatusLogger.log("Edit", "Edit mode exited")
    }

    onPresentedChanged: {
        if (!root.presented)
            root.targetWorkspaceId = 0
    }

    on_SettlingCloseChanged: {
        if (root._settlingClose && !unmapHoldTimer.running) {
            root._anchorWorkspace(root.monitor)
            unmapHoldTimer.restart()
        }
    }

    // Close anchored widget menu/panel when drawer shifts the card horizontally
    onDrawerOpenChanged: {
        if (root.widgetMenuOpen)
            root.closeWidgetMenu()
    }

    // Fallback in case the workspace event for the focus-clear bounce is missed
    Timer {
        id: bounceFallbackTimer

        interval: 60
        repeat: false
        onTriggered: {
            if (root._focusBounceActive && root._bounceTempWs > 0)
                root._completeFocusBounce()
        }
    }

    // 50ms IPC head start before dropping EditModeChromeWindow keyboardFocus (gotchas §12)
    Timer {
        id: focusReleaseTimer

        interval: 50
        repeat: false
        onTriggered: {
            root._focusHeld = false
        }
    }

    // 50ms IPC head start after ws.activate() before unmapping overlay surfaces (gotchas §12)
    Timer {
        id: unmapHoldTimer

        interval: 50
        repeat: false
        onTriggered: {
            root._closingHold = false
        }
    }

    // Wait for Hyprland's workspace switch transition (matches MatusLockService.lockDelayTimer)
    Timer {
        id: entryDelayTimer

        interval: 260
        repeat: false
        onTriggered: {
            root._focusBounceActive = false
            root._bounceTempWs = 0
            root._bounceReturnWs = 0
            root._bounceMonitor = ""
            if (root._openPending)
                root._activateEditMode(false)
        }
    }

    // Let the lifted Top layer and overlay chrome map before shrinking the card
    Timer {
        id: stageAnimTimer

        interval: 16
        repeat: false
        onTriggered: {
            if (root.active)
                root._stageAnimated = true
        }
    }

    Behavior on progress {
        NumberAnimation {
            id: progressAnim

            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on reveal {
        NumberAnimation {
            id: revealAnim

            duration: root._stageAnimated ? MatusMotion.durationEditRevealIn : MatusMotion.durationEditRevealOut
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
            onRunningChanged: if (running && root._stageAnimated)
                MatusSoundService.playUi("grid-sweep")
        }
    }

    Behavior on drawerProgress {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Connections {
        function onLockedChanged() {
            if (MatusLockService.locked)
                root.closeEditMode()
        }

        function onLockPendingChanged() {
            if (MatusLockService.lockPending)
                root.closeEditMode()
        }

        target: MatusLockService
    }

    Connections {
        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff)
                root.closeEditMode()
        }

        target: MatusIdleService
    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "activespecial" || event.name === "activespecialv2") {
                var parts = String(event.data || "").split(",")
                var monName = parts.length > 0 ? parts[parts.length - 1] : ""
                var specName = event.name === "activespecialv2" && parts.length >= 3 ? parts[1] : (parts.length >= 2 ? parts[0] : "")
                if (monName !== "") {
                    if (specName === "") {
                        if (!root._monitorActiveWsHasWindows(monName))
                            root._setStaleSpecial(monName, true)
                    } else {
                        root._setStaleSpecial(monName, false)
                    }
                }
            } else if (event.name === "workspace" || event.name === "workspacev2") {
                var wsId = parseInt(String(event.data || "").split(",")[0])
                if (root._focusBounceActive && root._bounceTempWs > 0 && wsId === root._bounceTempWs) {
                    root._completeFocusBounce()
                } else if (!root._focusBounceActive) {
                    var wsMon = Hyprland.monitors.values.find(function (m) {
                        return m.activeWorkspace && m.activeWorkspace.id === wsId
                    })
                    var targetMon = wsMon ? wsMon.name : (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "")
                    if (targetMon !== "")
                        root._setStaleSpecial(targetMon, false)
                }
            }
        }

        target: Hyprland
    }
}

import QtQuick
import qs.Core

// Adapter binding one backgroundWidgets config node to its wrapper: position/scale/mode persistence and defaults live here
BackgroundWidgetWrapper {
    id: entryRoot

    // Config node driving this widget (x/y/scale, optional sizeMode) — array entries use posXKey/posYKey
    required property var cfg
    property string logTag: ""
    property real defaultX: 100
    property real defaultY: 100
    property string posXKey: "x"
    property string posYKey: "y"
    property string modeKey: "sizeMode"
    property string defaultMode: ""
    // Exception widgets (Lyrics): the resize grip drives cfg.fontSize (native
    // text 14-32) instead of the GPU scale transform, which blurs shader FBO text
    property bool scaleToFontSize: false

    widgetScale: entryRoot.scaleToFontSize ? 1.0 : (entryRoot.cfg && entryRoot.cfg.scale > 0 ? entryRoot.cfg.scale : 1.0)
    initialX: entryRoot.cfg && entryRoot.cfg[posXKey] >= 0 ? entryRoot.cfg[posXKey] : entryRoot.defaultX
    initialY: entryRoot.cfg && entryRoot.cfg[posYKey] >= 0 ? entryRoot.cfg[posYKey] : entryRoot.defaultY
    currentMode: entryRoot.defaultMode !== "" ? (entryRoot.cfg[entryRoot.modeKey] || entryRoot.defaultMode) : ""

    onPositionCommitted: (newX, newY) => {
        if (MatusWidgetRegistry.itemId(entryRoot.registryId) !== "")
            return
        entryRoot.cfg[entryRoot.posXKey] = newX
        entryRoot.cfg[entryRoot.posYKey] = newY
        if (MatusEditMode.active && entryRoot.registryId !== "")
            MatusEditMode.patchWidget(entryRoot.registryId, {
                [entryRoot.posXKey]: newX,
                [entryRoot.posYKey]: newY
            }, {
                [entryRoot.posXKey]: entryRoot.dragStartX,
                [entryRoot.posYKey]: entryRoot.dragStartY
            })
        MatusLogger.log("BgW", entryRoot.logTag + " position committed: " + newX + ", " + newY)
    }

    // Persist scale (and position when it moved) — resizable widgets only
    onResizeCommitted: (newScale, newX, newY, posChanged) => {
        if (!entryRoot.resizable || MatusWidgetRegistry.itemId(entryRoot.registryId) !== "")
            return
        if (entryRoot.scaleToFontSize) {
            const prevFontSize = entryRoot.cfg.fontSize || 20
            const newFontSize = Math.max(14, Math.min(32, Math.round(prevFontSize * newScale / entryRoot.resizeStartScale)))
            var fontPatch = posChanged ? {
                [entryRoot.posXKey]: newX,
                [entryRoot.posYKey]: newY
            } : {}
            var fontUndoPatch = posChanged ? {
                [entryRoot.posXKey]: entryRoot.dragStartX,
                [entryRoot.posYKey]: entryRoot.dragStartY
            } : {}
            if (newFontSize !== prevFontSize) {
                entryRoot.cfg.fontSize = newFontSize
                fontPatch.fontSize = newFontSize
                fontUndoPatch.fontSize = prevFontSize
                MatusLogger.log("BgW", entryRoot.logTag + " font size committed: " + newFontSize)
            }
            if (posChanged) {
                entryRoot.cfg[entryRoot.posXKey] = newX
                entryRoot.cfg[entryRoot.posYKey] = newY
            }
            if (MatusEditMode.active && entryRoot.registryId !== "")
                MatusEditMode.patchWidget(entryRoot.registryId, fontPatch, fontUndoPatch)
            return
        }
        entryRoot.cfg.scale = newScale
        if (posChanged) {
            entryRoot.cfg[entryRoot.posXKey] = newX
            entryRoot.cfg[entryRoot.posYKey] = newY
        }
        if (MatusEditMode.active && entryRoot.registryId !== "") {
            var patch = {
                scale: newScale
            }
            var undoPatch = {
                scale: entryRoot.resizeStartScale
            }
            if (posChanged) {
                patch[entryRoot.posXKey] = newX
                patch[entryRoot.posYKey] = newY
                undoPatch[entryRoot.posXKey] = entryRoot.dragStartX
                undoPatch[entryRoot.posYKey] = entryRoot.dragStartY
            }
            MatusEditMode.patchWidget(entryRoot.registryId, patch, undoPatch)
        }
        MatusLogger.log("BgW", entryRoot.logTag + " scale committed: " + newScale)
    }

    onModeChanged: newMode => {
        var prevMode = entryRoot.currentMode
        entryRoot.cfg[entryRoot.modeKey] = newMode
        if (MatusEditMode.active && entryRoot.registryId !== "" && MatusWidgetRegistry.itemId(entryRoot.registryId) === "" && newMode !== prevMode)
            MatusEditMode.patchWidget(entryRoot.registryId, {
                [entryRoot.modeKey]: newMode
            }, {
                [entryRoot.modeKey]: prevMode
            })
        MatusLogger.log("BgW", entryRoot.logTag + " mode changed: " + newMode)
    }
}

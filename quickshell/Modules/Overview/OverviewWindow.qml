pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Modules.Overview.Components

PanelWindow {
    id: root

    required property ShellScreen overviewScreen
    property real progress: 0
    property string _hoveredAddress: ""
    property real surfaceOpacity: 1.0
    property bool isFading: false
    property bool isClosing: false
    property bool gestureActive: false
    property bool isActive: false
    property int windowRounding: 20

    readonly property real _screenCornerRadius: MatusConfig.appearance.screenCornerMode > 0 ? MatusConfig.appearance.screenCornerRadius : 0
    property string _activatedAddress: ""
    property int _targetWorkspaceId: -1
    property bool _targetIsSpecial: false
    property string _targetSpecialWsName: ""
    property bool _specialActive: false
    property string _specialWsName: ""
    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(root.overviewScreen)
    readonly property int _originX: (root._monitor && root._monitor.lastIpcObject && root._monitor.lastIpcObject.x !== undefined) ? root._monitor.lastIpcObject.x : (root.overviewScreen ? root.overviewScreen.x : 0)
    readonly property int _originY: (root._monitor && root._monitor.lastIpcObject && root._monitor.lastIpcObject.y !== undefined) ? root._monitor.lastIpcObject.y : (root.overviewScreen ? root.overviewScreen.y : 0)
    readonly property int _activeWorkspaceId: (root._monitor && root._monitor.activeWorkspace) ? root._monitor.activeWorkspace.id : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1)
    readonly property bool _parallaxActive: MatusConfig.configLoaded && MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0
    readonly property real _parallaxZoom: root._parallaxActive ? MatusConfig.wallpaper.parallaxZoom : 1.0
    readonly property int _parallaxChunkSize: 10
    readonly property int _currentWsId: (root._targetWorkspaceId > 0 && !root._targetIsSpecial) ? root._targetWorkspaceId : Math.max(1, root._activeWorkspaceId)
    readonly property real _wsFraction: Math.max(0, Math.min(1, ((root._currentWsId - 1) % root._parallaxChunkSize) / (root._parallaxChunkSize - 1)))
    readonly property real _targetFractionX: (root._parallaxActive && !MatusConfig.wallpaper.parallaxVertical) ? root._wsFraction : 0.5
    readonly property real _targetFractionY: (root._parallaxActive && MatusConfig.wallpaper.parallaxVertical) ? root._wsFraction : 0.5
    property real _parallaxFractionX: root._targetFractionX
    property real _parallaxFractionY: root._targetFractionY

    signal closeRequested
    signal windowActivated(bool switchedWorkspace, bool isScrollingLayout)

    function _resetSession(): void {
        root._activatedAddress = ""
        root._hoveredAddress = ""
        root._targetWorkspaceId = -1
        root._targetIsSpecial = false
        root._targetSpecialWsName = ""
        windowLayoutModel._frozenValues = []
        root._updateSpecialState()
        staleSizesTimer.restart()
        windowLayoutModel.requestRefresh()
    }

    function _scheduleGeometryRefresh(): void {
        Hyprland.refreshToplevels()
        staleSizesTimer.restart()
    }

    function _updateSpecialState(): void {
        if (root._monitor && root._monitor.lastIpcObject && root._monitor.lastIpcObject.specialWorkspace) {
            const name = root._monitor.lastIpcObject.specialWorkspace.name || ""
            root._specialActive = name.length > 0
            root._specialWsName = name
        } else {
            root._specialActive = false
            root._specialWsName = ""
        }
    }

    screen: root.overviewScreen
    WlrLayershell.namespace: "matushell:overview"
    WlrLayershell.layer: WlrLayer.Top
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: (root.isActive && (root.progress > 0.001 || root.gestureActive)) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    visible: root.isActive
    implicitWidth: root.overviewScreen ? root.overviewScreen.width : 0
    implicitHeight: root.overviewScreen ? root.overviewScreen.height : 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onIsActiveChanged: {
        if (root.isActive)
            root._resetSession()
    }

    // Reopening mid-close never deactivates the window, so a stale pick would
    // leave every thumbnail looking selected and unclickable.
    onIsClosingChanged: {
        if (!root.isClosing && root.isActive && root._activatedAddress.length > 0)
            root._resetSession()
    }

    Behavior on _parallaxFractionX {
        enabled: root._parallaxActive && root.isActive

        NumberAnimation {
            duration: MatusMotion.durationLong4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }

    Behavior on _parallaxFractionY {
        enabled: root._parallaxActive && root.isActive

        NumberAnimation {
            duration: MatusMotion.durationLong4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }

    // Coalesces bursts of Hyprland events into one toplevel refresh over the socket
    Timer {
        id: staleSizesTimer

        interval: MatusMotion.durationShort2
        onTriggered: {
            if (root.isActive && !root.isClosing)
                windowLayoutModel.requestRefresh()
        }
    }

    Item {
        focus: root.isActive
        Keys.onEscapePressed: root.closeRequested()
    }

    // Visual surface container
    Item {
        id: surfaceContainer

        anchors.fill: parent
        opacity: root.surfaceOpacity
        visible: opacity > 0.001
        layer.enabled: root.isFading

        // Wallpaper backing
        Loader {
            anchors.fill: parent
            z: 0
            sourceComponent: root._screenCornerRadius > 0 ? _roundedBacking : _plainBacking
        }

        Component {
            id: _roundedBacking

            ClippingRectangle {
                radius: root._screenCornerRadius
                color: "transparent"

                ParallaxWallpaper {}
            }
        }

        Component {
            id: _plainBacking

            Item {
                clip: true

                ParallaxWallpaper {}
            }
        }

        // Outer dark backdrop
        Rectangle {
            anchors.fill: parent
            radius: root._screenCornerRadius
            color: Theming.surfaceContainerLowest
            opacity: 0.85 * root.progress
            z: 1

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                enabled: root.progress > 0.05
                onClicked: root.closeRequested()
            }
        }

        // Fixed-size canvas scaled by transform to avoid FBO reallocations
        Item {
            id: bgCanvas

            readonly property real targetMargin: Math.round(96 * Theming.paddingMultiplier)

            anchors.fill: parent
            anchors.margins: targetMargin
            z: 2
            transform: Scale {
                id: bgScale

                origin.x: bgCanvas.width / 2
                origin.y: bgCanvas.height / 2
                xScale: bgCanvas.width > 0 ? 1 + (2 * bgCanvas.targetMargin / bgCanvas.width) * (1 - root.progress) : 1
                yScale: bgCanvas.height > 0 ? 1 + (2 * bgCanvas.targetMargin / bgCanvas.height) * (1 - root.progress) : 1
            }

            RectangularShadow {
                anchors.fill: parent
                radius: Math.round(40 * Theming.radiusMultiplier * root.progress)
                color: Theming.withAlpha(Theming.shadow, 0.45 * root.progress)
                blur: Math.round(30 * root.progress)
                spread: Math.round(10 * root.progress)
                visible: root.progress > 0.05
            }

            ClippingRectangle {
                anchors.fill: parent
                radius: Math.round(36 * Theming.radiusMultiplier * root.progress)
                color: Theming.surfaceContainer

                ParallaxWallpaper {
                    counterScaleX: 1 / bgScale.xScale
                    counterScaleY: 1 / bgScale.yScale
                    hostOffsetX: bgCanvas.targetMargin
                    hostOffsetY: bgCanvas.targetMargin
                    hostCenterX: bgCanvas.width / 2
                    hostCenterY: bgCanvas.height / 2
                }

                Rectangle {
                    anchors.fill: parent
                    color: Theming.withAlpha(Theming.surfaceDim, 0.25 * root.progress)
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    enabled: root.progress > 0.05
                    onClicked: root.closeRequested()
                }
            }
        }

        // Window thumbnail layer
        Item {
            id: windowLayer

            anchors.fill: parent
            z: 3

            ScriptModel {
                id: windowLayoutModel

                readonly property int canvasMargin: Math.round(96 * Theming.paddingMultiplier)
                readonly property int canvasPadding: Math.round(32 * Theming.paddingMultiplier)
                readonly property int gridOffsetX: canvasMargin + canvasPadding
                readonly property int gridOffsetY: canvasMargin + canvasPadding
                readonly property int gridAreaW: Math.max(100, root.width - (gridOffsetX * 2))
                readonly property int gridAreaH: Math.max(100, root.height - (gridOffsetY * 2))
                property var _frozenValues: []
                property var _computedValues: []

                function requestRefresh(): void {
                    if (!root.isActive || gridAreaW <= 0 || gridAreaH <= 0) {
                        _computedValues = []
                        return
                    }
                    if (root.isClosing && _frozenValues.length > 0)
                        return
                    const toplevels = Hyprland.toplevels
                    if (!toplevels) {
                        MatusLogger.warn("overview", "Hyprland.toplevels unavailable during layout refresh")
                        _computedValues = []
                        return
                    }

                    const all = (typeof toplevels.values === "function") ? Array.from(toplevels.values()) : (toplevels.values ? Array.from(toplevels.values) : [])
                    const mon = root._monitor
                    const monName = mon ? mon.name : ""
                    const windowList = []

                    for (let i = 0; i < all.length; i++) {
                        const w = all[i]
                        if (!w || !w.lastIpcObject)
                            continue
                        const ipc = w.lastIpcObject
                        if (ipc.mapped === false || ipc.hidden === true)
                            continue
                        if (!ipc.at || !ipc.size)
                            continue
                        if (w.monitor && w.monitor.name && monName && w.monitor.name !== monName)
                            continue
                        if (ipc.monitor !== undefined && mon && ipc.monitor !== mon.id)
                            continue
                        const wsName = w.workspace ? (w.workspace.name || "") : (ipc.workspace ? (ipc.workspace.name || "") : "")
                        const wsId = w.workspace ? w.workspace.id : (ipc.workspace ? ipc.workspace.id : -1)
                        const isSpecial = wsName.startsWith("special:") || wsName === "special"

                        if (!isSpecial && (wsId === undefined || wsId === null || wsId === -1))
                            continue
                        const isSpecialOnScreen = isSpecial && root._specialActive && (wsName === root._specialWsName)
                        const isRegularOnScreen = !isSpecial && !root._specialActive && (wsId === root._activeWorkspaceId)
                        const onScreen = isSpecialOnScreen || isRegularOnScreen

                        windowList.push({
                            "win": w,
                            "width": ipc.size[0],
                            "height": ipc.size[1],
                            "workspaceId": wsId,
                            "workspaceName": wsName,
                            "isSpecial": isSpecial,
                            "isOnScreen": onScreen,
                            "lastIpcObject": ipc
                        })
                    }

                    const scrollingWs = {}
                    const wsList = Hyprland.workspaces ? Hyprland.workspaces.values : []
                    for (let j = 0; j < wsList.length; j++) {
                        const wo = wsList[j].lastIpcObject
                        if (wo && wo.tiledLayout === "scrolling")
                            scrollingWs[wsList[j].id] = true
                    }

                    windowList.sort(function (a, b) {
                        if (a.isOnScreen !== b.isOnScreen)
                            return a.isOnScreen ? -1 : 1
                        if (a.isSpecial !== b.isSpecial)
                            return a.isSpecial ? 1 : -1
                        if (a.workspaceId !== b.workspaceId)
                            return a.workspaceId - b.workspaceId
                        // Scrolling strips read left to right, like the columns on screen
                        if (scrollingWs[a.workspaceId] && !a.lastIpcObject.floating && !b.lastIpcObject.floating) {
                            if (a.lastIpcObject.at[0] !== b.lastIpcObject.at[0])
                                return a.lastIpcObject.at[0] - b.lastIpcObject.at[0]
                            return a.lastIpcObject.at[1] - b.lastIpcObject.at[1]
                        }
                        return 0
                    })

                    const gap = Math.round(24 * Theming.spacingMultiplier)
                    const result = OverviewLayouts.doLayout(windowList, gridAreaW, gridAreaH, gap, gridOffsetX, gridOffsetY)
                    _frozenValues = result
                    _computedValues = result
                }

                objectProp: "address"

                values: {
                    if (!root.isActive || gridAreaW <= 0 || gridAreaH <= 0)
                        return []
                    if (root.isClosing && _frozenValues.length > 0)
                        return _frozenValues
                    return _computedValues
                }
            }

            Connections {
                function onRawEvent(ev) {
                    if (ev.name === "activespecial" || ev.name === "activespecialv2") {
                        root._updateSpecialState()
                        windowLayoutModel.requestRefresh()
                        return
                    }
                    if (!root.isActive)
                        return
                    switch (ev.name) {
                    case "openwindow":
                    case "closewindow":
                    case "changefloatingmode":
                    case "movewindow":
                    case "movewindowv2":
                    case "fullscreen":
                        root._scheduleGeometryRefresh()
                        break
                    default:
                        break
                    }
                }

                target: Hyprland
            }

            Repeater {
                id: winRepeater

                model: windowLayoutModel

                delegate: OverviewThumbnail {
                    required property var modelData

                    hoveredAddress: root._hoveredAddress
                    onHoverChanged: function (address, hovered) {
                        if (hovered)
                            root._hoveredAddress = address
                        else if (root._hoveredAddress === address)
                            root._hoveredAddress = ""
                    }
                    win: modelData.win
                    clientInfo: modelData.lastIpcObject
                    thumbW: modelData.width
                    thumbH: modelData.height
                    targetX: modelData.x
                    targetY: modelData.y
                    progress: root.progress
                    isActive: root.isActive
                    isClosing: root.isClosing
                    originX: root._originX
                    originY: root._originY
                    isOnScreen: modelData.isOnScreen
                    isSpecial: modelData.isSpecial
                    workspaceName: modelData.workspaceName
                    workspaceId: modelData.workspaceId !== undefined ? modelData.workspaceId : -1
                    activeWorkspaceId: root._activeWorkspaceId
                    targetWorkspaceId: root._targetWorkspaceId
                    targetIsSpecial: root._targetIsSpecial
                    targetSpecialWsName: root._targetSpecialWsName
                    screenWidth: root.overviewScreen ? root.overviewScreen.width : root.width
                    screenHeight: root.overviewScreen ? root.overviewScreen.height : root.height
                    specialActive: root._specialActive
                    specialWorkspaceName: root._specialWsName
                    activatedAddress: root._activatedAddress
                    windowRounding: root.windowRounding

                    onActivated: function (address, targetWs, isSpecial, specialWsName, isScrollingLayout) {
                        root._activatedAddress = address
                        root._targetIsSpecial = isSpecial
                        root._targetSpecialWsName = isSpecial ? specialWsName : ""
                        if (targetWs !== undefined && targetWs !== -1)
                            root._targetWorkspaceId = targetWs
                        const switchedWorkspace = isSpecial !== root._specialActive || (targetWs > 0 && targetWs !== root._activeWorkspaceId)
                        root.windowActivated(switchedWorkspace || isScrollingLayout, isScrollingLayout)
                    }
                    onCloseRequested: root.closeRequested()
                }
            }
        }
    }

    component ParallaxWallpaper: Image {
        id: wallImg

        property real counterScaleX: 1.0
        property real counterScaleY: 1.0
        property real hostOffsetX: 0
        property real hostOffsetY: 0
        property real hostCenterX: root.width / 2
        property real hostCenterY: root.height / 2
        readonly property url _defaultWallpaper: Qt.resolvedUrl("../../assets/wallpaper/matushell.png")
        property bool _loadFailed: false

        width: root.width * root._parallaxZoom
        height: root.height * root._parallaxZoom
        x: (root.width - width) * root._parallaxFractionX - wallImg.hostOffsetX
        y: (root.height - height) * root._parallaxFractionY - wallImg.hostOffsetY
        source: (!wallImg._loadFailed && MatusWallpaperService.stillImageUrl !== "") ? MatusWallpaperService.stillImageUrl : wallImg._defaultWallpaper
        fillMode: Image.PreserveAspectCrop
        cache: true
        // Synchronous decode hits the warm WallpaperContent/Lockscreen cache entry
        asynchronous: false
        sourceSize: root.overviewScreen ? Qt.size(Math.round(root.overviewScreen.width * root._parallaxZoom * Screen.devicePixelRatio), Math.round(root.overviewScreen.height * root._parallaxZoom * Screen.devicePixelRatio)) : undefined

        transform: Scale {
            origin.x: wallImg.hostCenterX - wallImg.x
            origin.y: wallImg.hostCenterY - wallImg.y
            xScale: wallImg.counterScaleX
            yScale: wallImg.counterScaleY
        }

        onStatusChanged: {
            if (status === Image.Error) {
                if (!wallImg._loadFailed)
                    MatusLogger.warn("overview", "Failed to load wallpaper image: " + wallImg.source)
                wallImg._loadFailed = true
            } else if (status === Image.Ready) {
                wallImg._loadFailed = false
            }
        }

        Connections {
            function onStillImageUrlChanged() {
                wallImg._loadFailed = false
            }

            target: MatusWallpaperService
        }
    }
}

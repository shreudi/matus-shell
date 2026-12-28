pragma ComponentBehavior: Bound

import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Bar
import qs.Modules.Bar.Island.Bubbles as IslandBubbles // scanner anchor: `as` keeps bubble components registered (IGNORE UNUSED IMPORTS)

Item {
    id: root

    readonly property alias bubbleRail: bubbleRail
    property var bar: null
    property bool expanded: false
    readonly property bool isOpen: isExpanded
    readonly property string dashboardView: expandedMode === IslandExpandedState.Mode.Dashboard ? expandedState.dashboardView : ""
    readonly property bool fixedMiddlePan: true
    readonly property real parallaxPanX: bar ? bar.width / 2 : width / 2

    property bool popupRegistered: false
    readonly property bool authActive: MatusPolkitService.isActive && MatusConfig.bar.island.polkit
    property bool powerActive: false
    readonly property bool suppressNotifPopup: expanded || powerActive || authActive
    readonly property bool notifPopupActive: !MatusEditMode.presented && MatusConfig.bar.island.notificationsPopup && MatusNotificationService.popups.length > 0 && !suppressNotifPopup
    readonly property bool isExpanded: expanded || authActive || powerActive || notifPopupActive
    // Keyboard focus intent: engages only when clicked, opened via shortcut, or during Polkit auth
    property bool keyboardEngaged: false
    readonly property bool isHovered: islandHoverHandler.hovered || (isExpanded && contentHoverHandler.hovered)
    readonly property int expandedMode: {
        if (authActive)
            return IslandExpandedState.Mode.Polkit
        if (powerActive)
            return IslandExpandedState.Mode.PowerMenu
        if (expanded)
            return IslandExpandedState.Mode.Dashboard
        if (notifPopupActive)
            return IslandExpandedState.Mode.NotificationPopup
        return IslandExpandedState.Mode.None
    }

    readonly property real compactHeight: root.bar && root.bar.geometry.isDynamicIslandNotch ? (Theming.islandHeight + Math.round(4 * Theming.paddingMultiplier)) : Theming.islandHeight
    readonly property real compactWidth: restState ? Math.max(Math.round(180 * Theming.paddingMultiplier), restState.implicitWidth) : Math.round(180 * Theming.paddingMultiplier)
    readonly property real expandedWidth: (expandedState ? expandedState.implicitWidth : 0) + Theming.panelPadding * 2
    readonly property real expandedHeight: Math.min((expandedState ? expandedState.implicitHeight : 0) + Theming.panelPadding * 2, root.bar && root.bar.screen ? Math.max(300, root.bar.screen.height - 80) : 480)
    readonly property real currentWidth: root.isExpanded ? root.expandedWidth : root.compactWidth
    readonly property real currentHeight: root.isExpanded ? root.expandedHeight : root.compactHeight
    property real effectiveRadius: (root.isExpanded || (root.bar && root.bar.geometry.isDynamicIslandNotch)) ? MatusConfig.bar.island.roundCornerSize : (currentHeight / 2)

    property int morphDuration: MatusMotion.durationFastSpatial
    property var morphCurve: MatusMotion.curveStandard
    property real hoverNudgeY: root._targetHoverNudgeY
    // Deform driven by connected notch spring or local IslandBackground spring.
    property var deforms: null
    readonly property var morphDeformMatrix: MatusConfig.bar.mode === "connected" ? BlobJelly.deform(root.deforms, "island") : islandBackground.deformMatrix

    readonly property bool _isPillMode: !!(root.bar && root.bar.geometry && root.bar.geometry.isDynamicIslandPill)
    readonly property bool _islandAtTop: !root.bar || !root.bar.geometry || root.bar.geometry.isVertical || root.bar.geometry.edge === BarGeometry.Edge.Start
    readonly property real _targetHoverNudgeY: {
        if (!root._isPillMode || !root.isExpanded)
            return 0
        const shift = Math.round(10 * Theming.paddingMultiplier)
        return root._islandAtTop ? shift : -shift
    }
    property var _pendingActionCallback: null
    readonly property bool _isClosingMorph: !root.isExpanded && (expandedState.visible || widthAnim.running || heightAnim.running)

    function registerPopup() {
        if (!popupRegistered) {
            popupRegistered = true
            MatusOverlays.activePopups++
        }
    }

    function unregisterPopup() {
        if (popupRegistered) {
            popupRegistered = false
            MatusOverlays.activePopups = Math.max(0, MatusOverlays.activePopups - 1)
        }
    }

    function open() {
        if (MatusEditMode.presented || authActive)
            return
        if (powerActive)
            closePower()
        if (MatusOverlays.activeOverlay && MatusOverlays.activeOverlay !== root)
            MatusOverlays.activeOverlay.close()
        MatusOverlays.activeOverlay = root
        registerPopup()
        openTimer.stop()
        expandedState.warmDashboard()
        expanded = true
    }

    function close() {
        if (authActive)
            return
        if (notifPopupActive) {
            if (MatusNotificationService.popups.length > 0)
                MatusNotificationService.dismissPopup(MatusNotificationService.popups[0])
            return
        }
        if (MatusOverlays.activeOverlay === root)
            MatusOverlays.activeOverlay = null
        unregisterPopup()
        openTimer.stop()
        expanded = false
        keyboardEngaged = false
        powerActive = false
        root.morphDuration = MatusMotion.durationDefaultSpatial
        root.morphCurve = MatusMotion.curveDefaultSpatial
        expandedState.closeSession()
    }

    function _flushPendingAction() {
        if (root._isClosingMorph || !root._pendingActionCallback)
            return
        const callback = root._pendingActionCallback
        root._pendingActionCallback = null
        Qt.callLater(callback)
    }

    function dispatchAfterClose(actionFn) {
        if (!actionFn)
            return
        if (root.isExpanded || root._isClosingMorph) {
            root._pendingActionCallback = actionFn
            if (root.isExpanded)
                root.close()
        } else {
            actionFn()
        }
    }

    function openPower() {
        if (MatusEditMode.presented || authActive || notifPopupActive)
            return
        if (expanded)
            close()
        if (MatusOverlays.activeOverlay && MatusOverlays.activeOverlay !== root)
            MatusOverlays.activeOverlay.close()
        MatusOverlays.activeOverlay = root
        registerPopup()
        openTimer.stop()
        keyboardEngaged = true
        root.morphDuration = MatusMotion.durationFastSpatial
        root.morphCurve = MatusMotion.curveStandard
        powerActive = true
        Qt.callLater(() => {
            expandedState.forceFocus()
        })
    }

    function closePower() {
        if (!powerActive)
            return
        root.close()
    }

    function toggle() {
        if (expanded)
            root.close()
        else
            root.open()
    }

    function toggleWithView(viewIndexOrName) {
        const idx = expandedState.getDashboardViewIndex(viewIndexOrName || "home")

        keyboardEngaged = true

        if (expanded) {
            if (expandedState.getDashboardActiveIndex() === idx) {
                root.close()
            } else {
                expandedState.selectDashboardView(idx)
            }
        } else {
            root.open()
            expandedState.selectDashboardView(idx)
        }
    }

    implicitWidth: currentWidth
    implicitHeight: currentHeight
    width: currentWidth
    height: currentHeight

    onExpandedChanged: {
        root.morphDuration = expanded ? MatusMotion.durationFastSpatial : MatusMotion.durationDefaultSpatial
        root.morphCurve = expanded ? MatusMotion.curveStandard : MatusMotion.curveDefaultSpatial
        if (expanded) {
            Qt.callLater(() => {
                focusCatcher.forceActiveFocus()
            })
        }
    }

    onIsHoveredChanged: {
        if (authActive || powerActive || notifPopupActive)
            return
        if (isHovered) {
            if (!expanded) {
                // Vertical bars open straight to the dashboard on island body hover.
                if (root.bar && root.bar.geometry && root.bar.geometry.isVertical)
                    open()
                else
                    openTimer.restart()
            }
        } else {
            openTimer.stop()
        }
    }

    onAuthActiveChanged: {
        if (authActive) {
            // Collapse directly because close()/closePower() no-op while authActive is true.
            expanded = false
            expandedState.closeSession()
            powerActive = false
            if (MatusOverlays.activeOverlay && MatusOverlays.activeOverlay !== root)
                MatusOverlays.activeOverlay.close()
            MatusOverlays.activeOverlay = root
            registerPopup()
            keyboardEngaged = true
            openTimer.stop()
            root.morphDuration = MatusMotion.durationFastSpatial
            root.morphCurve = MatusMotion.curveStandard
            Qt.callLater(() => {
                expandedState.forceFocus()
            })
        } else {
            if (MatusOverlays.activeOverlay === root)
                MatusOverlays.activeOverlay = null
            unregisterPopup()
            keyboardEngaged = false
            root.morphDuration = MatusMotion.durationDefaultSpatial
            root.morphCurve = MatusMotion.curveDefaultSpatial
        }
    }

    onNotifPopupActiveChanged: {
        if (notifPopupActive) {
            keyboardEngaged = false
            // Display-only notification face must not hold the fullscreen popup mask.
            if (MatusOverlays.activeOverlay === root)
                MatusOverlays.activeOverlay = null
            unregisterPopup()
            openTimer.stop()
            root.morphDuration = MatusMotion.durationFastSpatial
            root.morphCurve = MatusMotion.curveStandard
        } else if (!authActive && !powerActive && !expanded) {
            keyboardEngaged = false
            if (MatusOverlays.activeOverlay === root)
                MatusOverlays.activeOverlay = null
            unregisterPopup()
            root.morphDuration = MatusMotion.durationDefaultSpatial
            root.morphCurve = MatusMotion.curveDefaultSpatial
        }
    }

    on_IsClosingMorphChanged: {
        if (!root._isClosingMorph)
            root._flushPendingAction()
    }

    Component.onCompleted: MatusOverlays.dynamicIsland = root

    Component.onDestruction: {
        if (MatusOverlays.dynamicIsland === root)
            MatusOverlays.dynamicIsland = null
        if (MatusOverlays.activeOverlay === root)
            MatusOverlays.activeOverlay = null
        unregisterPopup()
    }

    onIsExpandedChanged: {
        if (!isExpanded && MatusOverlays.shellReady)
            MatusSoundService.playPanel(false)
    }

    Behavior on width {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            id: widthAnim

            duration: root.morphDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.morphCurve
        }
    }

    Behavior on height {
        enabled: MatusOverlays.shellReady

        NumberAnimation {
            id: heightAnim

            duration: root.morphDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.morphCurve
        }
    }

    Behavior on effectiveRadius {
        NumberAnimation {
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.morphCurve
        }
    }

    Behavior on hoverNudgeY {
        enabled: MatusOverlays.shellReady

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover delay timer
    Timer {
        id: openTimer

        interval: 150
        onTriggered: root.open()
    }

    // Watch for rest state workspace pager activation to adjust spatial morph speed
    Connections {
        function onIsWorkspaceActiveChanged() {
            if (!root.isExpanded) {
                root.morphDuration = restState.isWorkspaceActive ? MatusMotion.durationFastSpatial : MatusMotion.durationDefaultSpatial
                root.morphCurve = restState.isWorkspaceActive ? MatusMotion.curveStandard : MatusMotion.curveDefaultSpatial
            }
        }

        target: restState
    }

    // Input focus grabber: routes compositor keyboard focus to the island
    HyprlandFocusGrab {
        active: root.authActive || root.powerActive || (root.expanded && root.keyboardEngaged)
        windows: (root.bar && root.bar.shellPanel) ? [root.bar.shellPanel] : []
        onCleared: {
            if ((root.expanded && !root.authActive) || root.powerActive)
                root.close()
        }
    }

    // Island background shape (pill / notch) — rendered locally for independent modes
    IslandBackground {
        id: islandBackground

        bar: root.bar
        expanded: root.isExpanded
        maxWidth: Math.max(Math.round(640 * Theming.paddingMultiplier), root.compactWidth)
        maxHeight: Math.max(root.bar && root.bar.screen ? Math.max(300, root.bar.screen.height - 80) : 480, root.compactHeight)
        morphCurve: root.morphCurve
        visible: !root.bar || (!root.bar.geometry.isConnectedIsolated && !(root.bar.geometry && root.bar.geometry.isVertical && MatusConfig.bar.mode === "connected"))
        z: 0
    }

    // Dedicated bubble rail (left/right strips flanking the island outside its viewport clip)
    IslandBubbles.IslandBubbleRail {
        id: bubbleRail

        bar: root.bar
        island: root
        z: 2
    }

    // Clipped viewport container: frosted during rest ↔ expand and view crossfades
    FrostMorph {
        id: islandViewport

        transform: Matrix4x4 {
            matrix: root.morphDeformMatrix
        }

        progress: Math.max(restState.opacity, root.isExpanded ? expandedState.activeViewProgress : expandedState.opacity)
        anchors.fill: parent
        clip: true
        z: 1

        HoverHandler {
            id: contentHoverHandler
        }

        // Focus and Escape key catcher
        Item {
            id: focusCatcher

            anchors.fill: parent
            focus: root.isExpanded

            Keys.onEscapePressed: event => {
                root.close()
                event.accepted = true
            }
        }

        // Dedicated Rest State: dynamic text glances and transient workspace pager
        IslandRestState {
            id: restState

            bar: root.bar
            y: (root.bar && root.bar.geometry && root.bar.geometry.orientation === BarGeometry.Orientation.Horizontal && root.bar.geometry.edge === BarGeometry.Edge.End) ? (parent.height - height) : 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.compactWidth
            height: root.compactHeight
            isHovered: root.isHovered
            expanded: root.isExpanded
            suppressed: root.isExpanded
            opacity: root.isExpanded ? 0 : 1
            visible: opacity > 0.01
            onClicked: {
                root.keyboardEngaged = true
                root.toggle()
            }

            HoverHandler {
                id: islandHoverHandler
            }

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Dedicated Expanded State: Dashboard, Power Menu, and Polkit Auth
        IslandExpandedState {
            id: expandedState

            bar: root.bar
            anchors.fill: parent
            mode: root.expandedMode
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0.01
            onFocusRequested: root.close()
            onCloseRequested: root.close()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterClose(fn)

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }
}

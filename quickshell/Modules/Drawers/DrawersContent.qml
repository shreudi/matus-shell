import "../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Drawers.Dock
import qs.Modules.Drawers.Launcher

Item {
    id: root

    property var shellPanel: null
    property var screen: null
    property var deforms: null
    property bool needsKeyboardFocus: launcherActive
    property real revealProgress: 0
    property real orientationOffsetX: 0

    readonly property alias launcherHitbox: outsideClickCatcher
    readonly property alias dockEdgeHitbox: bottomEdgeArea
    readonly property alias dockContentHitbox: drawerViewport
    readonly property alias dockBufferHitbox: topBufferArea
    readonly property alias dockWidget: dockInstance
    readonly property alias isSlide: drawerMotion.isSlide
    readonly property Item launcherMaskItem: launcherActive ? outsideClickCatcher : null
    readonly property Item dockEdgeMaskItem: _dockHoverZoneActive ? bottomEdgeArea : null
    readonly property Item dockContentMaskItem: reveal ? drawerViewport : null
    readonly property Item dockBufferMaskItem: _dockHoverZoneActive && reveal ? topBufferArea : null
    readonly property Item dockPreviewMaskItem: dockPreview.shown ? dockPreview : null
    readonly property bool previewBgVisible: dockPreview.bgVisible
    readonly property real previewBgX: dockPreview.bgX
    readonly property real previewBgY: dockPreview.bgY
    readonly property real previewBgWidth: dockPreview.bgWidth
    readonly property real previewBgHeight: dockPreview.bgHeight
    readonly property real previewFloatOffsetX: dockPreview.floatOffsetX
    readonly property real previewFloatOffsetY: dockPreview.floatOffsetY
    // Float mode reserves frameInset so tiled windows clear the lifted dock strip.
    readonly property int dockReservationZone: _morphLauncherActive ? -1 : (dockInstance.exclusiveZoneHeight > 0 ? dockInstance.exclusiveZoneHeight + root.frameInset : -1)
    readonly property string dockPosition: MatusConfig.effectiveDockPosition()
    readonly property bool isVerticalDock: root.dockPosition === "left" || root.dockPosition === "right"
    readonly property bool dockAtStart: root.dockPosition === "top" || root.dockPosition === "left"
    readonly property int frameInset: (MatusConfig.bar.mode === "connected" ? MatusConfig.bar.connectedFrameThickness : 0) + (MatusConfig.dock.mode === "float" ? MatusConfig.dock.floatEdgeMargin : 0)
    readonly property bool launcherActive: Boolean(_activeLauncherLoader.item && _activeLauncherLoader.item.isOpen)
    readonly property bool morphLauncherActive: _morphLauncherActive
    readonly property real roundedCornerRadius: MatusConfig.dock.roundCornerRadius
    readonly property bool reveal: {
        if (MatusLockService.locked || MatusLockService.lockPending)
            return false
        if (MatusEditMode.active)
            return MatusEditMode.showDock && MatusConfig.dock.enabled && MatusTaskbarService.apps.length > 0
        return _morphLauncherActive || _showDock
    }
    readonly property bool revealAnimating: revealAnimation.running
    readonly property int panelWidth: {
        if (!_morphLauncherActive && !drawerMotion.isSlide)
            return dockInstance.desiredWidth
        if (!_morphLauncherActive && drawerMotion.slideWidth > 0)
            return _clampPanelWidth(drawerMotion.slideWidth)
        return _clampPanelWidth(launcherLoader.item ? launcherLoader.item.implicitWidth : Theming.dockPanelWidth)
    }
    readonly property int panelHeight: {
        if (_morphLauncherActive)
            return launcherLoader.item ? launcherLoader.item.implicitHeight : 400
        if (drawerMotion.isSlide)
            return drawerMotion.slideHeight > 0 ? drawerMotion.slideHeight : (launcherLoader.item ? launcherLoader.item.implicitHeight : 400)
        return dockInstance.desiredHeight
    }

    readonly property bool _dockAtTop: root.dockPosition === "top"
    readonly property int _overshootBuffer: MatusConfig.animation.overshootEnabled ? MatusMotion.panelOvershootBuffer : 0
    readonly property bool _isFloat: MatusConfig.dock.mode === "float"
    readonly property real _floatTranslateX: root.isVerticalDock ? ((root.dockAtStart ? -1 : 1) * (1 - Math.min(1, revealProgress)) * (drawerContent.width + frameInset + Math.round(10 * Theming.paddingMultiplier))) : 0
    readonly property real _floatTranslateY: !root.isVerticalDock ? ((_dockAtTop ? -1 : 1) * (1 - Math.min(1, revealProgress)) * (drawerContent.height + frameInset + Math.round(10 * Theming.paddingMultiplier))) : 0
    readonly property int _dotOverhangBuffer: Theming.dockConnectedYOffset
    readonly property bool _isSpotlight: MatusConfig.launcher.mode === "spotlight"
    readonly property Loader _activeLauncherLoader: _isSpotlight ? spotlightLoader : launcherLoader
    readonly property bool _morphLauncherActive: !_isSpotlight && launcherActive
    readonly property int _morphDuration: root._morphLauncherActive ? MatusMotion.durationDefaultSpatial : MatusMotion.durationLong3
    readonly property bool _spotlightActive: _isSpotlight && launcherActive
    readonly property bool _showDock: !_morphLauncherActive && dockInstance.isActive
    readonly property bool _dockHoverZoneActive: MatusConfig.dock.enabled && !MatusEditMode.presented && (!MatusConfig.dock.pinned || dockInstance.visHideDock)
    readonly property bool _dockHovered: bottomEdgeZone.hovered || contentHoverZone.hovered || topBufferZone.hovered || dockPreview.hovered
    property bool _ready: false
    property int _revealDuration: MatusMotion.durationDefaultSpatial
    property var _revealCurve: MatusMotion.curveDefaultSpatial

    function toggleLauncher() {
        // Never steal focus from edit mode or an active Polkit prompt.
        if (MatusEditMode.presented || MatusPolkitService.isActive)
            return
        if (!_isSpotlight)
            drawerMotion.latchMotion()
        MatusOverlays.requestOverlay("launcher")
    }

    function closeLauncher() {
        if (_activeLauncherLoader.item)
            _activeLauncherLoader.item.close()
    }

    function toggleCommand(name) {
        if (MatusEditMode.presented || MatusPolkitService.isActive)
            return
        if (!_isSpotlight)
            drawerMotion.latchMotion()
        MatusOverlays.requestOverlay("launcher", "toggleCommand", [name])
    }

    function _clampPanelWidth(desired) {
        const maxW = root.screen ? root.screen.width - 2 * (root.frameInset + Theming.spacingXl) : 0
        return maxW > 0 ? Math.min(desired, maxW) : desired
    }

    function _updateRevealMotion() {
        _revealDuration = _isFloat ? (reveal ? MatusMotion.durationMedium4 : MatusMotion.durationMedium3) : (reveal ? MatusMotion.durationDefaultSpatial : MatusMotion.durationLong3)
        _revealCurve = _isFloat ? (reveal ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveEmphasizedAccel) : MatusMotion.curveDefaultSpatial
    }

    anchors.fill: parent
    z: 3

    onRevealChanged: {
        _updateRevealMotion()
        revealProgress = reveal ? 1 : 0
        if (MatusOverlays.shellReady)
            MatusSoundService.playPanel(reveal)
    }

    onDockPositionChanged: {
        if (MatusOverlays.shellReady && !root.isVerticalDock) {
            orientationAnim.stop()
            root.orientationOffsetX = -Math.round(root.width > 0 ? root.width : 1920)
            orientationTimer.restart()
        }
    }

    on_IsSpotlightChanged: {
        if (launcherLoader.item && launcherLoader.item.isOpen)
            launcherLoader.item.close()
        if (spotlightLoader.item && spotlightLoader.item.isOpen)
            spotlightLoader.item.close()
        if (root._ready)
            MatusOverlays.registerOverlay("launcher", root._isSpotlight ? spotlightLoader : launcherLoader, true)
    }

    on_SpotlightActiveChanged: {
        if (_spotlightActive) {
            spotlightScaleAnim.stop()
            spotlightCard.scale = 0.82
            spotlightScaleAnim.start()
        } else {
            spotlightScaleAnim.stop()
        }
    }

    Component.onCompleted: {
        _updateRevealMotion()
        revealProgress = reveal ? 1 : 0
        _ready = true
        MatusOverlays.drawersContent = root
        MatusOverlays.registerOverlay("launcher", root._isSpotlight ? spotlightLoader : launcherLoader, true)
    }

    // Full-screen click catcher, active only while the launcher is open.
    MouseArea {
        id: outsideClickCatcher

        anchors.fill: parent
        visible: root.launcherActive
        onClicked: root.closeLauncher()
    }

    Timer {
        id: orientationTimer

        interval: MatusMotion.durationShort2
        onTriggered: orientationAnim.restart()
    }

    NumberAnimation {
        id: orientationAnim

        target: root
        property: "orientationOffsetX"
        from: -Math.round(root.width > 0 ? root.width : 1920)
        to: 0
        duration: MatusMotion.durationDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial
    }

    // Input focus grabber: routes compositor keyboard focus to the launcher on open
    HyprlandFocusGrab {
        active: root.launcherActive
        windows: root.shellPanel ? [root.shellPanel] : []
        onCleared: {
            if (root.launcherActive)
                root.closeLauncher()
        }
    }

    // Edge reveal trigger strip
    Item {
        id: bottomEdgeArea

        visible: root._dockHoverZoneActive
        z: 9999
        x: root.isVerticalDock ? (root.dockAtStart ? 0 : (parent.width - width)) : ((parent.width - width) / 2 + root.orientationOffsetX)
        y: root.isVerticalDock ? ((parent.height - height) / 2) : (!root._dockAtTop ? (parent.height - height) : 0)
        width: root.isVerticalDock ? (root.reveal ? root.frameInset : (root.frameInset + 6)) : root.panelWidth
        height: root.isVerticalDock ? root.panelHeight : (root.reveal ? root.frameInset : (root.frameInset + 6))

        HoverHandler {
            id: bottomEdgeZone
        }
    }

    DrawerMotion {
        id: drawerMotion

        dockEnabled: MatusConfig.dock.enabled
        launcherActive: root._morphLauncherActive
        revealProgress: root.revealProgress
        launcherItem: launcherLoader.item
    }

    // Clipped drawer viewport hosting dock and morph launcher
    Item {
        id: drawerViewport

        width: root.panelWidth + (root.isVerticalDock && !root._isFloat ? root._overshootBuffer + root._dotOverhangBuffer : 0)
        height: drawerContent.height + (!root.isVerticalDock && !root._isFloat ? root._overshootBuffer + root._dotOverhangBuffer : 0)
        // Bake offsets into x/y (not transform: Translate) so mask Region tracks them.
        x: root.isVerticalDock ? ((root.dockAtStart ? (root.frameInset - root._dotOverhangBuffer) : (parent.width - width - (root.frameInset - root._dotOverhangBuffer))) + (root._isFloat ? root._floatTranslateX : 0)) : ((parent.width - width) / 2 + root.orientationOffsetX)
        y: root.isVerticalDock ? ((parent.height - height) / 2) : ((!root._dockAtTop ? (parent.height - height - (root.frameInset - root._dotOverhangBuffer)) : (root.frameInset - root._dotOverhangBuffer)) + (root._isFloat ? root._floatTranslateY : 0))
        clip: true
        focus: true

        HoverHandler {
            id: contentHoverZone

            enabled: root.reveal
        }

        Item {
            id: drawerContent

            transform: Matrix4x4 {
                matrix: BlobJelly.deform(root.deforms, "drawer")
            }

            x: {
                if (!root.isVerticalDock || root._isFloat)
                    return 0
                const progress = MatusConfig.animation.jellyStrength > 0 ? Math.max(0, Math.min(1, root.revealProgress)) : root.revealProgress
                return root.dockAtStart ? (root._dotOverhangBuffer - (drawerContent.width + root._dotOverhangBuffer) * (1 - progress)) : (root._overshootBuffer + (drawerContent.width + root._dotOverhangBuffer) * (1 - progress))
            }
            y: {
                if (root.isVerticalDock || root._isFloat)
                    return 0
                const progress = MatusConfig.animation.jellyStrength > 0 ? Math.max(0, Math.min(1, root.revealProgress)) : root.revealProgress
                return root._dockAtTop ? (root._dotOverhangBuffer - (drawerContent.height + root._dotOverhangBuffer) * (1 - progress)) : (root._overshootBuffer + (drawerContent.height + root._dotOverhangBuffer) * (1 - progress))
            }
            width: root.panelWidth
            height: root.panelHeight

            Dock {
                id: dockInstance

                anchors.fill: parent
                panelScreen: root.screen
                dockPosition: root.dockPosition
                hovered: root._dockHovered
                previewCardHovered: dockPreview.hovered
                opacity: (root._morphLauncherActive || drawerMotion.isSlide || (!dockInstance.isActive && root.revealProgress <= 0)) ? 0 : 1
                visible: opacity > 0.01

                onLauncherRequested: root.toggleLauncher()

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            Loader {
                id: launcherLoader

                active: false
                asynchronous: true
                anchors.fill: parent
                opacity: (root._morphLauncherActive || (drawerMotion.isSlide && root.revealProgress > 0)) ? 1 : 0
                visible: opacity > 0.01
                focus: true
                sourceComponent: Launcher {}
                onLoaded: MatusOverlays.notifyLoaded("launcher")

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Slide motions skip size animations (off-screen snaps + frozen
            // exit); size animates in Morph sessions and in-launcher switches.
            Behavior on height {
                enabled: !drawerMotion.isSlide || root.revealProgress >= 1

                MatusAnim {
                    duration: root._morphDuration
                    easing.bezierCurve: MatusMotion.curveDefaultSpatial
                }
            }
        }

        // See Behavior on height above.
        Behavior on width {
            enabled: !drawerMotion.isSlide || root.revealProgress >= 1

            MatusAnim {
                duration: root._morphDuration
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }
    }

    // Centered Spotlight launcher card — scales from center on open, fades on close.
    Item {
        id: spotlightCard

        readonly property bool _expanded: spotlightLoader.item ? spotlightLoader.item.hasContent : false

        width: root._clampPanelWidth(spotlightLoader.item ? spotlightLoader.item.implicitWidth : Theming.dockPanelWidth)
        height: {
            const desired = spotlightLoader.item ? spotlightLoader.item.implicitHeight : 0
            const maxH = root.screen ? root.screen.height - 2 * (root.frameInset + Theming.spacingXl) : desired
            return maxH > 0 ? Math.min(desired, maxH) : desired
        }
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        transformOrigin: Item.Center
        opacity: root._spotlightActive ? 1 : 0
        visible: opacity > 0.01
        focus: root._spotlightActive

        // Floating card background + shadow (group-opacity FBO when translucent; bypassed in Liquid Glass mode)
        Item {
            id: spotlightBg

            readonly property int _shadowMargin: Theming.shellShadowBlurMax

            anchors.fill: parent
            anchors.margins: -spotlightBg._shadowMargin
            opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
            layer.enabled: spotlightCard.visible && !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999

            Rectangle {
                id: spotlightBgRect

                anchors.fill: parent
                anchors.margins: spotlightBg._shadowMargin
                radius: spotlightCard._expanded ? Theming.radiusLg : (height / 2)
                color: Theming.liquidGlassActive ? "transparent" : Theming.surface

                Behavior on radius {
                    enabled: root._spotlightActive && spotlightCard.opacity > 0.01

                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                MatusShellShadow {
                    active: spotlightCard.opacity > 0.01
                }

                MatusLiquidGlass {
                    anchors.fill: parent
                    visible: Theming.liquidGlassActive
                    radius: spotlightBgRect.radius
                    screenX: spotlightCard.x
                    screenY: spotlightCard.y
                }
            }
        }

        // Crisp border painted outside the group-opacity FBO
        Rectangle {
            z: 1
            anchors.fill: parent
            visible: Theming.shellBorderEnabled && !Theming.liquidGlassActive
            radius: spotlightBgRect.radius
            color: "transparent"
            border.width: Theming.shellBorderWidth
            border.color: Theming.shellBorderColor
        }

        // Absorb clicks inside the card so they don't fall through to outsideClickCatcher
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: function (event) {
                if (spotlightLoader.item)
                    spotlightLoader.item.forceSearchFocus()
                event.accepted = true
            }
        }

        // Clipped content host for the Spotlight Launcher
        Item {
            anchors.fill: parent
            clip: true

            Loader {
                id: spotlightLoader

                active: false
                asynchronous: true
                anchors.fill: parent
                focus: true
                sourceComponent: Launcher {
                    spotlightMode: true
                }
                onLoaded: MatusOverlays.notifyLoaded("launcher")
            }
        }

        MatusAnim {
            id: spotlightScaleAnim

            target: spotlightCard
            property: "scale"
            to: 1.0
            type: MatusAnim.DefaultSpatial
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on width {
            enabled: root._spotlightActive && !spotlightScaleAnim.running

            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }

        Behavior on height {
            enabled: root._spotlightActive && spotlightCard.opacity > 0.01

            MatusAnim {
                type: MatusAnim.DefaultSpatial
            }
        }
    }

    // Anti-close buffer
    Item {
        id: topBufferArea

        visible: root._dockHoverZoneActive && root.reveal
        z: 9999
        x: root.isVerticalDock ? (root.dockAtStart ? (drawerViewport.x + drawerViewport.width) : (drawerViewport.x - width)) : ((parent.width - width) / 2)
        y: root.isVerticalDock ? ((parent.height - height) / 2) : (!root._dockAtTop ? (drawerViewport.y - height) : (drawerViewport.y + drawerViewport.height))
        width: root.isVerticalDock ? Math.round(Theming.dockHeight / 2) : root.panelWidth
        height: root.isVerticalDock ? root.panelHeight : Math.round(Theming.dockHeight / 2)

        HoverHandler {
            id: topBufferZone
        }
    }

    // Dock hover preview
    DockPreview {
        id: dockPreview

        z: 10001
        dockAtTop: root._dockAtTop
        dockPosition: root.dockPosition
        x: {
            if (root.isVerticalDock)
                return root.dockAtStart ? (drawerViewport.x + drawerContent.x + drawerContent.width + Theming.spacing) : (drawerViewport.x + drawerContent.x - width - Theming.spacing)
            const desired = drawerViewport.x + dockInstance.previewAnchorX - width / 2
            const margin = Theming.spacing
            const minX = screen ? screen.x + margin : margin
            const maxX = screen ? screen.x + screen.width - width - margin : drawerViewport.width - width - margin
            return Math.max(minX, Math.min(desired, Math.max(minX, maxX)))
        }
        y: {
            if (!root.isVerticalDock)
                return root._dockAtTop ? (drawerViewport.y + drawerContent.y + drawerContent.height + Theming.spacing) : (drawerViewport.y + drawerContent.y - height - Theming.spacing)
            const desired = drawerViewport.y + dockInstance.previewAnchorY - height / 2
            const margin = Theming.spacing
            const minY = screen ? screen.y + margin : margin
            const maxY = screen ? screen.y + screen.height - height - margin : parent.height - height - margin
            return Math.max(minY, Math.min(desired, Math.max(minY, maxY)))
        }
        app: root.reveal && !MatusEditMode.presented ? dockInstance.previewApp : null
        // Width cap: largest whole-card count (capped at 3) that fits the screen width so
        // the card is never wider than the bounds, and a fitting row centers exactly.
        maxWidth: {
            const m = Theming.spacingXl * 2
            const availableWidth = screen ? screen.width : drawerViewport.width
            const room = availableWidth - 2 * m
            const p = dockPreview.cardPadding
            const t = dockPreview.thumbWidth
            const n = Math.max(1, Math.min(3, Math.floor((room - p) / (t + p))))
            return n * t + (n + 1) * p
        }
    }

    Connections {
        function onSleepRequested() {
            root.closeLauncher()
        }

        function onLockRequested() {
            root.closeLauncher()
        }

        function onScreenIsOffChanged() {
            if (MatusIdleService.screenIsOff)
                root.closeLauncher()
        }

        target: MatusIdleService
    }

    // only animate reveal after shell ready
    Behavior on revealProgress {
        enabled: root._ready && MatusOverlays.shellReady

        // Float mode matches Sidebar float's emphasized motion tokens.
        NumberAnimation {
            id: revealAnimation

            duration: root._revealDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._revealCurve
        }
    }
}

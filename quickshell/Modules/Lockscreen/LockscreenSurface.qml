pragma ComponentBehavior: Bound

import "../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Lockscreen.Components

WlSessionLockSurface {
    id: root

    required property WlSessionLock lock
    readonly property bool isPrimary: root.screen === Quickshell.screens[0]

    readonly property real _fieldWidth: Math.round(360 * Theming.paddingMultiplier)
    readonly property real _topMargin: Math.round(96 * Theming.paddingMultiplier)
    readonly property real _sideMargin: Math.round(72 * Theming.paddingMultiplier)
    readonly property real _bottomMargin: Math.round(56 * Theming.paddingMultiplier)

    readonly property color _resolvedBlurColor: (MatusConfig.configLoaded && MatusConfig.lockscreen.blurColor === "shadow") ? Theming.shadow : Theming.surface
    readonly property bool _materialFrostActive: root.isPrimary && root.visible && !Theming.liquidGlassActive && MatusConfig.appearance.blurEnabled && Theming.shellSurfaceOpacity < 0.999
    property real _bgBlur: 0.0
    property real _bgScale: 1.035
    property bool _anyHolding: false
    property bool _surfaceReady: false
    readonly property var _player: MatusMprisService.activePlayer

    // Parallax matches desktop wallpaper 1:1 to avoid transition nudge
    readonly property string _monName: root.screen ? root.screen.name : ""
    readonly property bool _parallaxActive: MatusConfig.configLoaded && MatusConfig.lockscreen.parallaxEnabled && MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0
    readonly property real _parallaxZoom: root._parallaxActive ? MatusConfig.wallpaper.parallaxZoom : 1.0
    readonly property int _parallaxChunkSize: 10
    readonly property int _currentLockWsId: {
        if (root._monName && MatusLockService.temporaryWorkspaces[root._monName] !== undefined)
            return Math.max(1, MatusLockService.temporaryWorkspaces[root._monName])
        return Math.max(1, Hyprland.monitorFor(root.screen)?.activeWorkspace?.id ?? 1)
    }
    readonly property real _lockWsFraction: Math.max(0, Math.min(1, ((root._currentLockWsId - 1) % root._parallaxChunkSize) / (root._parallaxChunkSize - 1)))
    readonly property real _parallaxFractionX: (root._parallaxActive && !MatusConfig.wallpaper.parallaxVertical) ? root._lockWsFraction : 0.5
    readonly property real _parallaxFractionY: (root._parallaxActive && MatusConfig.wallpaper.parallaxVertical) ? root._lockWsFraction : 0.5

    function _restoreFocus(): void {
        if (!keyHandler.activeFocus)
            keyHandler.forceActiveFocus()
    }

    color: "transparent"
    Component.onCompleted: root._restoreFocus()

    // Intro animation
    ParallelAnimation {
        id: initAnim

        running: true

        NumberAnimation {
            target: root
            property: "_bgBlur"
            from: 0.0
            to: 1.0
            duration: MatusMotion.durationMedium4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }

        NumberAnimation {
            target: root
            property: "_bgScale"
            from: 1.035
            to: 1.000
            duration: MatusMotion.durationLong4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedDecel
        }

        SequentialAnimation {
            PauseAnimation {
                duration: MatusMotion.durationShort2
            }

            ParallelAnimation {
                NumberAnimation {
                    target: content
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: MatusMotion.durationFastEffects
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveDefaultEffects
                }

                NumberAnimation {
                    target: content
                    property: "scale"
                    from: 0.94
                    to: 1.0
                    duration: MatusMotion.durationFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveFastSpatial
                }

                NumberAnimation {
                    target: contentSlide
                    property: "y"
                    from: Math.round(16 * Theming.paddingMultiplier)
                    to: 0
                    duration: MatusMotion.durationFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveFastSpatial
                }
            }

            ScriptAction {
                script: root._surfaceReady = true
            }
        }
    }

    // Unlock exit animation
    ParallelAnimation {
        id: unlockAnim

        running: false

        NumberAnimation {
            target: content
            property: "opacity"
            to: 0
            duration: MatusMotion.durationFastEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultEffects
        }

        NumberAnimation {
            target: content
            property: "scale"
            to: 0.96
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: root
            property: "_bgBlur"
            to: 0.0
            duration: MatusMotion.durationMedium4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }

        NumberAnimation {
            target: root
            property: "_bgScale"
            to: 1.035
            duration: MatusMotion.durationMedium4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }

    // Focus sink for outside clicks
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root._restoreFocus()
    }

    // Base tint behind blur
    Rectangle {
        anchors.fill: parent
        color: root._resolvedBlurColor
        opacity: root._bgBlur * (MatusConfig.configLoaded ? (MatusConfig.lockscreen.tintStrength / 100) : 0.0)
    }

    // Wallpaper source matching desktop parallax
    Item {
        id: wallpaperViewport

        anchors.fill: parent
        clip: true
        scale: root._bgScale
        transformOrigin: Item.Center
        visible: false

        Image {
            id: wallpaperSource

            property bool _loadFailed: false
            readonly property url _defaultWallpaper: Qt.resolvedUrl("../../assets/wallpaper/matushell.png")
            readonly property real _cacheZoom: (MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.parallaxZoom > 1.0) ? MatusConfig.wallpaper.parallaxZoom : 1.0

            width: root._parallaxActive ? (parent.width * root._parallaxZoom) : parent.width
            height: root._parallaxActive ? (parent.height * root._parallaxZoom) : parent.height
            x: root._parallaxActive ? (-(width - parent.width) * root._parallaxFractionX) : 0
            y: root._parallaxActive ? (-(height - parent.height) * root._parallaxFractionY) : 0
            source: (!wallpaperSource._loadFailed && MatusWallpaperService.stillImageUrl !== "") ? MatusWallpaperService.stillImageUrl : wallpaperSource._defaultWallpaper
            fillMode: Image.PreserveAspectCrop
            // Synchronous decode prevents a black flash when locking
            asynchronous: false
            cache: true
            sourceSize: Qt.size(Math.round(parent.width * wallpaperSource._cacheZoom * Screen.devicePixelRatio), Math.round(parent.height * wallpaperSource._cacheZoom * Screen.devicePixelRatio))
            onStatusChanged: {
                if (status === Image.Error)
                    wallpaperSource._loadFailed = true
                else if (status === Image.Ready)
                    wallpaperSource._loadFailed = false
            }

            Connections {
                function onStillImageUrlChanged() {
                    wallpaperSource._loadFailed = false
                }

                target: MatusWallpaperService
            }
        }
    }

    // Blur, scrim, and vignette stack
    Item {
        id: blurContainer

        anchors.fill: parent
        opacity: 1.0

        ShaderEffectSource {
            id: wallpaperSourceItem

            anchors.fill: parent
            sourceItem: wallpaperViewport
            smooth: true
            visible: false
        }

        MultiEffect {
            id: wallpaperBlur

            anchors.fill: parent
            source: wallpaperSourceItem
            scale: 1.0
            blurEnabled: MatusConfig.configLoaded ? MatusConfig.lockscreen.blurStrength > 0 : true
            blur: (MatusConfig.configLoaded ? (MatusConfig.lockscreen.blurStrength / 100) : 1.0) * root._bgBlur
            blurMax: 64
            blurMultiplier: 1.0
            autoPaddingEnabled: false
        }

        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(root._resolvedBlurColor, MatusConfig.configLoaded ? (MatusConfig.lockscreen.tintStrength / 100) : 0.0)
            opacity: root._bgBlur
        }

        ShaderEffect {
            id: vignetteShader

            readonly property color vignetteColor: (MatusConfig.configLoaded && MatusConfig.lockscreen.vignetteColor === "surface") ? Theming.surface : Theming.shadow
            readonly property real innerRadius: 0.35
            readonly property real maxAlpha: 0.60

            anchors.fill: parent
            opacity: (MatusConfig.configLoaded ? (MatusConfig.lockscreen.vignetteStrength / 100) : 0.65) * root._bgBlur
            visible: opacity > 0
            blending: true
            fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/lockvignette.frag.qsb")
        }
    }

    // Shared blurred wallpaper capture for Liquid Glass refraction
    ShaderEffectSource {
        id: lockBackdropSource

        anchors.fill: parent
        sourceItem: blurContainer
        live: Theming.liquidGlassActive && root.isPrimary && root.visible
        smooth: true
        recursive: false
        visible: false
    }

    Item {
        id: lockBackdropAdapter

        readonly property bool ready: Theming.liquidGlassActive && root.isPrimary && lockBackdropSource.width > 0 && lockBackdropSource.height > 0
        readonly property Item texture: lockBackdropSource
        readonly property real grain: 1

        width: 0
        height: 0
        visible: false
    }

    // Half-res frosted backdrop shared by lockscreen elements in translucent Material mode
    ShaderEffectSource {
        id: materialFrostRaw

        anchors.fill: parent
        sourceItem: blurContainer
        textureSize: root._materialFrostActive ? Qt.size(Math.max(1, Math.round(root.width / 2)), Math.max(1, Math.round(root.height / 2))) : Qt.size(1, 1)
        live: root._materialFrostActive
        smooth: true
        recursive: false
        visible: false
    }

    MultiEffect {
        id: materialFrostBlur

        anchors.fill: parent
        source: materialFrostRaw
        visible: false
        blurEnabled: root._materialFrostActive
        blur: 1.0
        blurMax: 32
        autoPaddingEnabled: false
    }

    // Unlock ripple wave
    LockRippleEffect {
        id: rippleEffect

        anchors.fill: parent
        visible: root.isPrimary
        z: 2
    }

    // Password key input handler
    FocusScope {
        id: keyHandler

        enabled: true
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: function (event) {
            event.accepted = true
            if (event.key === Qt.Key_CapsLock) {
                // Query daemon for real state — local toggles desync on auto-repeat
                if (MatusDaemonService.isConnected)
                    MatusDaemonService.send("get_keyboard_locks")
                return
            }

            if (event.key === Qt.Key_Escape) {
                MatusLockService.clearBuffer()
                return
            }

            if (MatusLockService.isAuthenticating)
                return
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                return
            if (event.key === Qt.Key_Backspace) {
                if (MatusLockService.isError)
                    MatusLockService.isError = false
                MatusLockService.buffer = MatusLockService.buffer.slice(0, -1)
                return
            }
            if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
                MatusLockService.submitPassword()
                return
            }
            if (event.text && event.text !== "" && event.text.length === 1) {
                if (event.text.charCodeAt(0) < 32)
                    return
                if (MatusLockService.isError)
                    MatusLockService.isError = false
                MatusLockService.buffer += event.text
            }
        }
    }

    // Foreground lockscreen content
    Item {
        id: content

        anchors.fill: parent
        opacity: 0
        scale: 1.0
        transformOrigin: Item.Center
        visible: root.isPrimary
        z: 3

        transform: Translate {
            id: contentSlide
        }

        // Frosted wallpaper slices behind lockscreen pills in translucent Material mode
        Repeater {
            model: root._materialFrostActive ? pillsField.shapes : []

            ClippingRectangle {
                id: frostPill

                required property var modelData

                x: frostPill.modelData.x
                y: frostPill.modelData.y
                width: frostPill.modelData.width
                height: frostPill.modelData.height
                radius: frostPill.height / 2
                color: "transparent"
                z: -2

                ShaderEffectSource {
                    anchors.fill: parent
                    sourceItem: materialFrostBlur
                    sourceRect: Qt.rect(frostPill.x, frostPill.y, frostPill.width, frostPill.height)
                    live: root._materialFrostActive
                    smooth: true
                    recursive: false
                }
            }
        }

        // Shared SDF chrome field for lockscreen pills
        LockBlobField {
            id: pillsField

            anchors.fill: parent
            z: -1
            backdropOverride: lockBackdropAdapter
            sceneOrigin: Qt.point(0, 0)
            sceneSize: Qt.size(root.width, root.height)
            shapes: {
                const list = []
                if (passwordField.visible && passwordField.width > 0 && passwordField.height > 0) {
                    list.push(BlobFieldShapes.pillShape("lockPassword", Qt.rect(authColumn.x + passwordField.x, authColumn.y + passwordField.y, passwordField.width, passwordField.height), {
                        material: 1
                    }))
                }
                if (quickTools.visible && quickTools.width > 0 && quickTools.height > 0) {
                    list.push(BlobFieldShapes.pillShape("lockQuickTools", Qt.rect(quickTools.x, quickTools.y, quickTools.width, quickTools.height), {
                        material: 1
                    }))
                }
                if (powerMenu.visible && powerMenu.width > 0 && powerMenu.height > 0) {
                    list.push(BlobFieldShapes.pillShape("lockPowerMenu", Qt.rect(powerMenu.x, powerMenu.y, powerMenu.width, powerMenu.height), {
                        material: 1
                    }))
                }
                if (notificationsCard.visible && notificationsCard.overflowVisible) {
                    list.push(BlobFieldShapes.pillShape("notifOverflow", Qt.rect(notificationsCard.x + notificationsCard.overflowRect.x, notificationsCard.y + notificationsCard.overflowRect.y, notificationsCard.overflowRect.width, notificationsCard.overflowRect.height), {
                        material: 1
                    }))
                }
                return list
            }
        }

        // Clock and glance/media stack (top-left)
        ColumnLayout {
            id: clockSection

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: root._sideMargin
            anchors.topMargin: root._topMargin
            spacing: 0

            LockClock {
                id: lockClock

                visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showClock
            }

            LockAtAGlance {
                player: root._player
                visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showAtAGlance
            }
        }

        // Notifications deck (top-right)
        LockNotificationsCard {
            id: notificationsCard

            anchors.right: parent.right
            anchors.top: clockSection.top
            anchors.topMargin: Math.round(30 * Theming.paddingMultiplier)
            anchors.rightMargin: root._sideMargin
            backdrop: lockBackdropAdapter
            materialFrost: root._materialFrostActive ? materialFrostBlur : null
            visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showNotifications
        }

        // Auth column (bottom-center)
        ColumnLayout {
            id: authColumn

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root._bottomMargin
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MatusMaskedImage {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.round(76 * Theming.paddingMultiplier)
                implicitHeight: Math.round(76 * Theming.paddingMultiplier)
                radius: width / 2
                color: Theming.withAlpha(Theming.surfaceContainerHigh, 0.5)
                source: MatusFaceService.faceUrl
                sourceSize: Qt.size(Math.round(implicitWidth * Screen.devicePixelRatio), Math.round(implicitHeight * Screen.devicePixelRatio))
                cache: false
                fallbackIcon: "person"
                fallbackIconColor: Theming.surfaceOn
                fallbackIconSize: Math.round(38 * Theming.fontMultiplier)
                fallbackIconFill: 1
                visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showAvatar
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                text: MatusSystemService.username || (MatusLockService.userName ? MatusLockService.userName : "User")
                size: Math.round(Theming.fontSizeLarge * 1.25)
                weight: MatusText.Weight.DemiBold
                color: Theming.surfaceOn
            }

            LockPasswordField {
                id: passwordField

                Layout.alignment: Qt.AlignHCenter
                maxWidth: root._fieldWidth
                buffer: MatusLockService.buffer
                isError: MatusLockService.isError
                isAuthenticating: MatusLockService.isAuthenticating
                isCapsLock: MatusLockService.capsLock
                onSubmitted: {
                    MatusLockService.submitPassword()
                    root._restoreFocus()
                }
                onFocusRequested: root._restoreFocus()
            }

            RowLayout {
                id: hintRow

                Layout.alignment: Qt.AlignHCenter
                spacing: Theming.spacingSm
                opacity: root._anyHolding ? 1 : Theming.opacityHint

                MatusIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: "touch_app"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    font.pixelSize: Theming.fontSizeSmallie
                }

                MatusText {
                    Layout.alignment: Qt.AlignVCenter
                    text: root._anyHolding ? "Hold to confirm..." : "Hold destructive actions to confirm"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeSmallie
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Quick tools pill (bottom-left)
        LockQuickTools {
            id: quickTools

            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: root._sideMargin
            anchors.bottomMargin: root._bottomMargin
            visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showQuickTools
            onFocusRequested: root._restoreFocus()
        }

        // Power menu pill (bottom-right)
        LockPowerMenu {
            id: powerMenu

            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: root._sideMargin
            anchors.bottomMargin: root._bottomMargin
            visible: MatusConfig.configLoaded && MatusConfig.lockscreen.showPowerMenu
            onFocusRequested: root._restoreFocus()
            onAnyHoldingChanged: root._anyHolding = powerMenu.anyHolding
        }
    }

    // Status pill and error toast (top-center)
    LockToast {
        id: toast

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.round(24 * Theming.paddingMultiplier)
        z: 4
        opacity: 0
        visible: root.isPrimary
        backdrop: lockBackdropAdapter
        materialFrost: root._materialFrostActive ? materialFrostBlur : null
        sceneX: toast.x + toastSlide.x
        sceneY: toast.y + toastSlide.y
        sceneSize: Qt.size(root.width, root.height)

        transform: Translate {
            id: toastSlide
        }
    }

    RevealAnim {
        target: toast
        trigger: root._surfaceReady && root.isPrimary
        slide: toastSlide
        vertical: true
        offset: -Math.round(18 * Theming.paddingMultiplier)
        fromScale: 0.92
        delayBase: 60
    }

    // Screen bezel corners
    Item {
        anchors.fill: parent
        visible: MatusConfig.configLoaded && MatusConfig.appearance.screenCorners.mode !== "off"
        z: 1000

        RoundCorner {
            anchors.left: parent.left
            anchors.top: parent.top
            corner: RoundCorner.CornerEnum.TopLeft
            implicitSize: MatusConfig.appearance.screenCorners.radius
            color: "#000000"
        }

        RoundCorner {
            anchors.right: parent.right
            anchors.top: parent.top
            corner: RoundCorner.CornerEnum.TopRight
            implicitSize: MatusConfig.appearance.screenCorners.radius
            color: "#000000"
        }

        RoundCorner {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            corner: RoundCorner.CornerEnum.BottomLeft
            implicitSize: MatusConfig.appearance.screenCorners.radius
            color: "#000000"
        }

        RoundCorner {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            corner: RoundCorner.CornerEnum.BottomRight
            implicitSize: MatusConfig.appearance.screenCorners.radius
            color: "#000000"
        }
    }

    Connections {
        function onUnlockingChanged() {
            if (MatusLockService.unlocking) {
                rippleEffect.startRipple(root.width / 2, root.height / 2)
                unlockAnim.restart()
            }
        }

        function onLockedChanged() {
            if (MatusLockService.locked) {
                root._bgBlur = 1.0
                root._bgScale = 1.0
                root._surfaceReady = true
            } else {
                root._surfaceReady = false
                root._bgBlur = 0.0
                root._bgScale = 1.035
            }
        }

        function onIsErrorChanged() {
            if (MatusLockService.isError) {
                toast.show()
                root._restoreFocus()
            }
        }

        function onBufferChanged() {
            if (MatusLockService.buffer !== "")
                toast.dismiss()
        }

        target: MatusLockService
    }
}

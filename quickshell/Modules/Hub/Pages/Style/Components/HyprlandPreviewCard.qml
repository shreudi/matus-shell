pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual

// Hero live preview card reflecting rounding, border, gaps, opacity, blur, shadow, and real Hyprland animation curves.
MatusConnectedRect {
    id: root

    property var windowState: ({})
    property string previewStatus: ""

    property bool _animating: false
    property string _phase: ""
    property bool _onWs2: false
    property string _activeProfile: ""
    property string _activeWsStyle: ""

    // Animated stage progress values driven by the profile's real Hyprland curves.
    property real _openProgress: 1.0
    property real _tileProgress: 1.0
    property real _swapProgress: 0.0
    property real _wsProgress: 0.0

    readonly property bool _animationsEnabled: root.windowState?.animationsEnabled ?? true
    readonly property int _rounding: Math.max(0, Math.min(28, Math.round(root.windowState?.rounding ?? 18)))
    readonly property int _borderSize: Math.max(0, Math.min(8, Math.round(root.windowState?.borderSize ?? 0)))
    readonly property real _gapsIn: Math.max(0, Math.min(24, Number(root.windowState?.gapsIn ?? 5)))
    readonly property real _gapsOut: Math.max(0, Math.min(32, Number(root.windowState?.gapsOut ?? 15)))
    readonly property bool _singleMode: root.windowState?.opacitySingleMode ?? false
    readonly property real _activeOpacity: Math.max(0.25, Math.min(1.0, Number(root._singleMode ? (root.windowState?.singleWindowOpacity ?? 0.92) : (root.windowState?.activeOpacity ?? 0.92))))
    readonly property real _inactiveOpacity: Math.max(0.25, Math.min(1.0, Number(root._singleMode ? (root.windowState?.singleWindowOpacity ?? 0.92) : (root.windowState?.inactiveOpacity ?? 0.86))))
    readonly property bool _blurEnabled: root.windowState?.blur?.enabled ?? true
    readonly property int _blurSize: Math.max(0, Math.min(20, Math.round(root.windowState?.blur?.size ?? 10)))
    readonly property int _blurPasses: Math.max(1, Math.min(4, Math.round(root.windowState?.blur?.passes ?? 3)))
    readonly property bool _shadowEnabled: root.windowState?.shadow?.enabled ?? true
    readonly property real _shadowRange: Math.max(0, Math.min(40, Number(root.windowState?.shadow?.range ?? 25)))
    readonly property string _wsStyle: root._activeWsStyle !== "" ? root._activeWsStyle : String(root.windowState?.workspaceStyle ?? "slide")
    readonly property string _profile: root._activeProfile !== "" ? root._activeProfile : String(root.windowState?.animationProfile ?? "m3-hybrid")

    // Exact Hyprland profile specs mirrored from dots/hypr/animations/*.lua (speed * 100ms).
    readonly property var _spec: {
        const specs = {
            "m3-expressive": {
                label: "M3 Expressive",
                inStyle: "slide",
                inMs: 400,
                inCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0],
                outMs: 200,
                outCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0],
                moveMs: 500,
                moveCurve: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0],
                wsMs: 700,
                wsCurve: [0.39, 1.29, 0.35, 0.98, 1.0, 1.0]
            },
            "m3-hybrid": {
                label: "M3 Hybrid",
                inStyle: "popin",
                inMs: 400,
                inCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0],
                outMs: 200,
                outCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0],
                moveMs: 500,
                moveCurve: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0],
                wsMs: 800,
                wsCurve: [0.27, 1.06, 0.18, 1.0, 1.0, 1.0]
            },
            "m3-emphasized": {
                label: "M3 Emphasized",
                inStyle: "popin",
                inMs: 400,
                inCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0],
                outMs: 200,
                outCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0],
                moveMs: 500,
                moveCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0],
                wsMs: 600,
                wsCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
            },
            "m3-standard": {
                label: "M3 Standard",
                inStyle: "popin",
                inMs: 300,
                inCurve: [0.0, 0.0, 0.0, 1.0, 1.0, 1.0],
                outMs: 200,
                outCurve: [0.3, 0.0, 1.0, 1.0, 1.0, 1.0],
                moveMs: 500,
                moveCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0],
                wsMs: 600,
                wsCurve: [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
            },
            "simple": {
                label: "Simple",
                inStyle: "popin",
                inMs: 400,
                inCurve: [0.0, 0.75, 0.15, 1.0, 1.0, 1.0],
                outMs: 300,
                outCurve: [0.0, 0.75, 0.15, 1.0, 1.0, 1.0],
                moveMs: 400,
                moveCurve: [0.0, 0.75, 0.15, 1.0, 1.0, 1.0],
                wsMs: 500,
                wsCurve: [0.0, 0.75, 0.15, 1.0, 1.0, 1.0]
            }
        }
        return specs[root._profile] || specs["m3-expressive"]
    }

    function _resetToRest(): void {
        root._animating = false
        root._phase = ""
        root._openProgress = 1.0
        root._tileProgress = 1.0
        root._swapProgress = 0.0
        root._wsProgress = 0.0
        root._onWs2 = false
        root._activeProfile = ""
        root._activeWsStyle = ""
        root.previewStatus = ""
    }

    function play(profileOverride: string, wsStyleOverride: string, mode: string): void {
        fullSeq.stop()
        workspaceSeq.stop()
        snapResetTimer.stop()

        root._activeProfile = profileOverride || ""
        root._activeWsStyle = wsStyleOverride || ""
        root.previewStatus = root._spec.label

        if (!root._animationsEnabled) {
            root._animating = false
            root._onWs2 = !root._onWs2
            root._openProgress = 1.0
            root._tileProgress = 1.0
            root._swapProgress = 0.0
            root._wsProgress = root._onWs2 ? 1.0 : 0.0
            root._phase = "Instant"
            snapResetTimer.restart()
            return
        }

        if (mode === "workspace") {
            root._openProgress = 1.0
            root._tileProgress = 1.0
            root._swapProgress = 0.0
            root._wsProgress = 0.0
            workspaceSeq.restart()
            return
        }

        // Start seamless cycle from resting 2-window layout on WS 1.
        root._openProgress = 1.0
        root._tileProgress = 1.0
        root._swapProgress = 0.0
        root._wsProgress = 0.0
        root._onWs2 = false
        fullSeq.restart()
    }

    implicitHeight: Math.round(240 * Theming.paddingMultiplier)

    Timer {
        id: snapResetTimer

        interval: MatusMotion.durationLong2
        onTriggered: root._resetToRest()
    }

    // Seamless choreography returning to exact resting state on WS 1:
    // Close+Expand -> Open+Tile -> Move (swap) -> Workspace 1->2->1 -> Move back
    SequentialAnimation {
        id: fullSeq

        onStarted: root._animating = true
        onStopped: {
            if (!workspaceSeq.running && !snapResetTimer.running)
                root._resetToRest()
        }

        // Phase 1: Close Editor & expand Terminal to full width using real windowsOut
        ScriptAction {
            script: {
                root._phase = "Tiling"
                root._onWs2 = false
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "_openProgress"
                from: 1.0
                to: 0.0
                duration: root._spec.outMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root._spec.outCurve
            }

            NumberAnimation {
                target: root
                property: "_tileProgress"
                from: 1.0
                to: 0.0
                duration: root._spec.moveMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root._spec.moveCurve
            }
        }

        PauseAnimation {
            duration: MatusMotion.durationShort4
        }

        // Phase 2: Window B opens alongside Window A while tiling opens space
        ScriptAction {
            script: root._phase = "Open"
        }

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "_openProgress"
                from: 0.0
                to: 1.0
                duration: root._spec.inMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root._spec.inCurve
            }

            NumberAnimation {
                target: root
                property: "_tileProgress"
                from: 0.0
                to: 1.0
                duration: root._spec.moveMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root._spec.moveCurve
            }
        }

        PauseAnimation {
            duration: MatusMotion.durationShort4
        }

        // Phase 3: Windows swap slots using windowsMove curve
        ScriptAction {
            script: root._phase = "Move"
        }

        NumberAnimation {
            target: root
            property: "_swapProgress"
            from: 0.0
            to: 1.0
            duration: root._spec.moveMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.moveCurve
        }

        PauseAnimation {
            duration: MatusMotion.durationShort4
        }

        // Phase 4: Workspace 1 -> Workspace 2 -> Workspace 1
        ScriptAction {
            script: {
                root._phase = "Workspace"
                root._onWs2 = true
            }
        }

        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 0.0
            to: 1.0
            duration: root._spec.wsMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.wsCurve
        }

        PauseAnimation {
            duration: MatusMotion.durationMedium1
        }

        ScriptAction {
            script: root._onWs2 = false
        }

        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 1.0
            to: 0.0
            duration: root._spec.wsMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.wsCurve
        }

        PauseAnimation {
            duration: MatusMotion.durationShort4
        }

        // Phase 5: Swap windows smoothly back to original positions on WS 1
        ScriptAction {
            script: root._phase = "Move"
        }

        NumberAnimation {
            target: root
            property: "_swapProgress"
            from: 1.0
            to: 0.0
            duration: root._spec.moveMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.moveCurve
        }

        ScriptAction {
            script: root._resetToRest()
        }
    }

    // Short choreography for workspace transition selector changes
    SequentialAnimation {
        id: workspaceSeq

        onStarted: root._animating = true
        onStopped: {
            if (!fullSeq.running && !snapResetTimer.running)
                root._resetToRest()
        }

        ScriptAction {
            script: {
                root._phase = "Workspace"
                root._onWs2 = true
            }
        }

        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 0.0
            to: 1.0
            duration: root._spec.wsMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.wsCurve
        }

        PauseAnimation {
            duration: MatusMotion.durationMedium1
        }

        ScriptAction {
            script: root._onWs2 = false
        }

        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 1.0
            to: 0.0
            duration: root._spec.wsMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._spec.wsCurve
        }

        ScriptAction {
            script: root._resetToRest()
        }
    }

    ClippingRectangle {
        id: frameClip

        anchors.fill: parent
        anchors.margins: Math.round(8 * Theming.paddingMultiplier)
        radius: Math.round(18 * Theming.radiusMultiplier)
        color: Theming.surfaceContainerHighest

        // Wallpaper backdrop
        MatusWallVisual {
            id: wallImg

            anchors.fill: parent
            poster: true
            decodeSize: Qt.size(Math.round(Math.max(width, 1) * Screen.devicePixelRatio), Math.round(Math.max(height, 1) * Screen.devicePixelRatio))
            path: MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()
        }

        // Subtle fallback gradient when no wallpaper is loaded
        Rectangle {
            anchors.fill: parent
            visible: wallImg.status !== Image.Ready
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: root.effTone.frame
                }
                GradientStop {
                    position: 1.0
                    color: root.effTone.bg
                }
            }
        }

        // Dual workspace viewport
        Item {
            id: viewport

            readonly property real pad: Math.round(root._gapsOut * 0.85) + Math.round(10 * Theming.paddingMultiplier)
            readonly property real topInset: Math.round(32 * Theming.paddingMultiplier)
            readonly property real gap: Math.round(root._gapsIn * 1.1)
            readonly property bool isVert: root._wsStyle === "slidevert" || root._wsStyle === "slidefadevert"
            readonly property bool isFade: root._wsStyle === "slidefade" || root._wsStyle === "slidefadevert"
            readonly property real travel: isVert ? height : width
            readonly property real p: root._wsProgress
            readonly property real pClamped: Math.max(0.0, Math.min(1.0, p))

            anchors.fill: parent
            clip: true

            // Workspace 1 (primary tiled pair)
            Item {
                id: ws1

                readonly property real innerX: viewport.pad
                readonly property real innerY: viewport.topInset + Math.round(viewport.pad * 0.65)
                readonly property real innerW: Math.max(0, viewport.width - viewport.pad * 2)
                readonly property real innerH: Math.max(0, viewport.height - innerY - viewport.pad)
                readonly property real leftColW: Math.max(0, (innerW - viewport.gap) * 0.58)
                readonly property real rightColW: Math.max(0, innerW - leftColW - viewport.gap)
                readonly property real t: root._tileProgress
                readonly property real s: root._swapProgress

                // Slot coordinates interpolated across tile + swap phases
                readonly property real winAW: innerW + (leftColW - innerW) * t
                readonly property real winAX: innerX + (innerW - leftColW) * s
                readonly property real winBX: innerX + (leftColW + viewport.gap) * (1.0 - s)
                readonly property real winBW: rightColW

                width: viewport.width
                height: viewport.height
                x: viewport.isVert ? 0 : Math.round(-viewport.p * viewport.travel)
                y: viewport.isVert ? Math.round(-viewport.p * viewport.travel) : 0
                scale: viewport.isFade ? (1.0 - 0.14 * viewport.pClamped) : 1.0
                opacity: viewport.isFade ? Math.max(0.0, 1.0 - viewport.pClamped) : 1.0
                visible: opacity > 0.001

                MockWindow {
                    id: winA

                    x: ws1.winAX
                    y: ws1.innerY
                    width: ws1.winAW
                    height: ws1.innerH
                    title: "Terminal"
                    active: true
                }

                MockWindow {
                    id: winB

                    readonly property real openClamped: Math.max(0.0, Math.min(1.0, root._openProgress))
                    readonly property bool isSlideIn: root._spec.inStyle === "slide"
                    readonly property real slideOffset: isSlideIn ? (1.0 - root._openProgress) * Math.round(38 * Theming.paddingMultiplier) : 0

                    x: ws1.winBX + slideOffset
                    y: ws1.innerY + (isSlideIn ? slideOffset * 0.6 : 0)
                    width: ws1.winBW
                    height: ws1.innerH
                    scale: isSlideIn ? 1.0 : (0.80 + 0.20 * root._openProgress)
                    opacity: openClamped
                    visible: openClamped > 0.001
                    title: "Editor"
                    active: false
                }
            }

            // Workspace 2 (secondary workspace preview)
            Item {
                id: ws2

                readonly property real innerX: viewport.pad
                readonly property real innerY: viewport.topInset + Math.round(viewport.pad * 0.65)
                readonly property real innerW: Math.max(0, viewport.width - viewport.pad * 2)
                readonly property real innerH: Math.max(0, viewport.height - innerY - viewport.pad)
                readonly property real cardW: Math.max(0, innerW * 0.78)

                width: viewport.width
                height: viewport.height
                x: viewport.isVert ? 0 : Math.round((1.0 - viewport.p) * viewport.travel)
                y: viewport.isVert ? Math.round((1.0 - viewport.p) * viewport.travel) : 0
                scale: viewport.isFade ? (0.86 + 0.14 * viewport.pClamped) : 1.0
                opacity: viewport.isFade ? viewport.pClamped : 1.0
                visible: opacity > 0.001 && root._wsProgress > 0.001

                MockWindow {
                    x: ws2.innerX + (ws2.innerW - ws2.cardW) * 0.5
                    y: ws2.innerY
                    width: ws2.cardW
                    height: ws2.innerH
                    title: "Browser · WS 2"
                    active: true
                }
            }
        }

        // Top-left live preview badge
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Math.round(10 * Theming.paddingMultiplier)
            radius: height / 2
            color: Theming.withAlpha(Theming.surfaceContainerHighest, 0.88)
            implicitWidth: badgeRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
            implicitHeight: Math.round(24 * Theming.paddingMultiplier)

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: Math.round(6 * Theming.spacingMultiplier)

                MatusIcon {
                    text: root._animationsEnabled ? "visibility" : "motion_photos_off"
                    color: root.effTone.acc
                    font.pixelSize: Math.round(13 * Theming.fontMultiplier)
                }

                MatusText {
                    text: {
                        if (!root._animationsEnabled)
                            return "Animations off"
                        if (root.previewStatus !== "" && root._phase !== "")
                            return root.previewStatus + " · " + root._phase
                        if (root.previewStatus !== "")
                            return root.previewStatus
                        return "Live preview"
                    }
                    color: Theming.surfaceOn
                    size: Math.round(11 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                }
            }
        }

        // Top-right mini workspace indicator pills
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(10 * Theming.paddingMultiplier)
            radius: height / 2
            color: Theming.withAlpha(Theming.surfaceContainerHighest, 0.88)
            implicitWidth: wsPills.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
            implicitHeight: Math.round(24 * Theming.paddingMultiplier)

            RowLayout {
                id: wsPills

                anchors.centerIn: parent
                spacing: Math.round(4 * Theming.spacingMultiplier)

                Repeater {
                    model: [1, 2]

                    Rectangle {
                        required property int modelData
                        readonly property bool current: (modelData === 2) === root._onWs2

                        Layout.preferredWidth: current ? Math.round(18 * Theming.paddingMultiplier) : Math.round(8 * Theming.paddingMultiplier)
                        Layout.preferredHeight: Math.round(8 * Theming.paddingMultiplier)
                        radius: height / 2
                        color: current ? root.effTone.acc : Theming.withAlpha(Theming.surfaceOn, 0.25)

                        Behavior on Layout.preferredWidth {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }
            }
        }

        // Bottom-right play/replay button (always clickable to restart cleanly)
        MatusButton {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(10 * Theming.paddingMultiplier)
            text: root._animating ? "Replay" : "Play"
            iconName: root._animating ? "replay" : "play_arrow"
            size: MatusButton.Size.S
            tone: root.effTone
            active: true
            onClicked: root.play("", "", "all")
        }
    }

    component MockWindow: Item {
        id: win

        property string title: ""
        property bool active: false

        readonly property real winOpacity: win.active ? root._activeOpacity : root._inactiveOpacity
        readonly property color borderColor: root._borderSize > 0 ? (win.active ? root.effTone.acc : Theming.withAlpha(Theming.outlineVariant, 0.65)) : "transparent"
        readonly property color surfaceColor: {
            const base = win.active ? Theming.surfaceContainerLow : Theming.surfaceContainer
            if (!root._blurEnabled)
                return base
            const alpha = win.active ? Math.max(0.56, 0.92 - (root._blurSize * root._blurPasses * 0.008)) : Math.max(0.5, 0.88 - (root._blurSize * root._blurPasses * 0.008))
            return Theming.withAlpha(base, alpha)
        }

        // Uses RectangularShadow directly to preview Hyprland's compositor window shadow rather than shell chrome.
        RectangularShadow {
            anchors.fill: parent
            visible: root._shadowEnabled
            radius: root._rounding
            blur: win.active ? root._shadowRange : root._shadowRange * 0.72
            spread: 0
            offset: Qt.vector2d(0, Math.round((win.active ? 4 : 3) * Theming.paddingMultiplier))
            color: Theming.withAlpha(Theming.shadow, win.active ? 0.42 : 0.28)
            z: -1
        }

        Rectangle {
            anchors.fill: parent
            radius: root._rounding
            color: win.borderColor
            opacity: win.winOpacity

            Rectangle {
                anchors.fill: parent
                anchors.margins: root._borderSize
                radius: Math.max(0, root._rounding - root._borderSize)
                color: win.surfaceColor
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    // Window header bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(5 * Theming.spacingMultiplier)

                        Rectangle {
                            width: Math.round(7 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            color: win.active ? root.effTone.acc : Theming.withAlpha(Theming.surfaceOn, 0.28)
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: win.title
                            color: win.active ? Theming.surfaceOn : Theming.surfaceVariantOn
                            size: Math.round(10 * Theming.fontMultiplier)
                            weight: win.active ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                            elide: Text.ElideRight
                        }
                    }

                    // Minimal skeleton bars
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(7 * Theming.paddingMultiplier)
                        radius: height / 2
                        color: Theming.withAlpha(Theming.surfaceOn, win.active ? 0.14 : 0.09)
                    }

                    Rectangle {
                        Layout.preferredWidth: parent.width * (win.active ? 0.68 : 0.54)
                        Layout.preferredHeight: Math.round(7 * Theming.paddingMultiplier)
                        radius: height / 2
                        color: Theming.withAlpha(Theming.surfaceOn, win.active ? 0.10 : 0.07)
                    }

                    Item {
                        Layout.fillHeight: true
                    }
                }
            }
        }
    }
}

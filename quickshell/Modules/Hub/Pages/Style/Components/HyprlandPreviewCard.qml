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
    property bool _onWs2: false
    property real _wsProgress: 0.0
    property real _winProgress: 1.0
    property string _activeProfile: ""
    property string _activeWsStyle: ""

    readonly property bool _animationsEnabled: root.windowState?.animationsEnabled ?? true
    readonly property int _rounding: Math.max(0, Math.min(28, Math.round(root.windowState?.rounding ?? 14)))
    readonly property int _borderSize: Math.max(0, Math.min(8, Math.round(root.windowState?.borderSize ?? 2)))
    readonly property real _gapsIn: Math.max(0, Math.min(24, Number(root.windowState?.gapsIn ?? 5)))
    readonly property real _gapsOut: Math.max(0, Math.min(32, Number(root.windowState?.gapsOut ?? 10)))
    readonly property bool _singleMode: root.windowState?.opacitySingleMode ?? false
    readonly property real _activeOpacity: Math.max(0.25, Math.min(1.0, Number(_singleMode ? (root.windowState?.singleWindowOpacity ?? 1.0) : (root.windowState?.activeOpacity ?? 1.0))))
    readonly property real _inactiveOpacity: Math.max(0.25, Math.min(1.0, Number(_singleMode ? (root.windowState?.singleWindowOpacity ?? 1.0) : (root.windowState?.inactiveOpacity ?? 0.92))))
    readonly property bool _blurEnabled: root.windowState?.blur?.enabled ?? true
    readonly property int _blurSize: Math.max(0, Math.min(20, Math.round(root.windowState?.blur?.size ?? 8)))
    readonly property int _blurPasses: Math.max(1, Math.min(4, Math.round(root.windowState?.blur?.passes ?? 2)))
    readonly property bool _shadowEnabled: root.windowState?.shadow?.enabled ?? true
    readonly property real _shadowRange: Math.max(0, Math.min(40, Number(root.windowState?.shadow?.range ?? 16)))
    readonly property string _wsStyle: root._activeWsStyle !== "" ? root._activeWsStyle : String(root.windowState?.workspaceStyle ?? "slide")
    readonly property string _profile: root._activeProfile !== "" ? root._activeProfile : String(root.windowState?.animationProfile ?? "m3-expressive")
    readonly property real _speedFactor: {
        if (root._profile !== "simple")
            return 1.0
        const spd = Math.max(20, Math.min(200, Number(root.windowState?.animationSpeed ?? 100)))
        return 100.0 / spd
    }
    readonly property int _wsDuration: {
        if (root._profile === "m3-expressive")
            return 700
        if (root._profile === "m3-hybrid" || root._profile === "m3-standard")
            return 800
        return Math.round(500 * root._speedFactor)
    }
    readonly property var _wsCurve: {
        if (root._profile === "m3-expressive")
            return [0.39, 1.29, 0.35, 0.98, 1.0, 1.0]
        if (root._profile === "m3-hybrid" || root._profile === "m3-standard")
            return [0.27, 1.06, 0.18, 1.0, 1.0, 1.0]
        return [0.0, 0.75, 0.15, 1.0, 1.0, 1.0]
    }
    readonly property int _winDuration: {
        if (root._profile === "m3-expressive")
            return 450
        if (root._profile === "m3-hybrid")
            return 420
        if (root._profile === "m3-standard")
            return 300
        return Math.round(400 * root._speedFactor)
    }
    readonly property var _winCurve: {
        if (root._profile === "m3-expressive" || root._profile === "m3-hybrid")
            return [0.38, 1.21, 0.22, 1.0, 1.0, 1.0]
        if (root._profile === "m3-standard")
            return [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
        return [0.0, 0.75, 0.15, 1.0, 1.0, 1.0]
    }
    readonly property int _fadeDuration: {
        if (root._profile === "m3-expressive")
            return 220
        if (root._profile === "m3-hybrid" || root._profile === "m3-standard")
            return 300
        return Math.round(280 * root._speedFactor)
    }
    readonly property var _fadeCurve: {
        if (root._profile === "m3-expressive")
            return [0.34, 0.80, 0.34, 1.0, 1.0, 1.0]
        return [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
    }

    function _profileLabel(id: string): string {
        if (id === "m3-expressive")
            return "M3 Expressive"
        if (id === "m3-hybrid")
            return "M3 Hybrid"
        if (id === "m3-standard")
            return "M3 Standard"
        return "Simple"
    }

    function play(profileOverride: string, wsStyleOverride: string): void {
        root._activeProfile = profileOverride || ""
        root._activeWsStyle = wsStyleOverride || ""
        root.previewStatus = root._profileLabel(root._profile)

        if (!root._animationsEnabled) {
            previewSeq.stop()
            root._animating = false
            root._onWs2 = !root._onWs2
            root._wsProgress = root._onWs2 ? 1.0 : 0.0
            root._winProgress = 1.0
            snapResetTimer.restart()
            return
        }

        previewSeq.stop()
        root._wsProgress = 0.0
        root._winProgress = 0.0
        previewSeq.restart()
    }

    implicitHeight: Math.round(230 * Theming.paddingMultiplier)

    Timer {
        id: snapResetTimer

        interval: MatusMotion.durationLong2
        onTriggered: {
            root._activeProfile = ""
            root._activeWsStyle = ""
            root.previewStatus = ""
        }
    }

    SequentialAnimation {
        id: previewSeq

        onStarted: root._animating = true
        onFinished: {
            root._animating = false
            root._wsProgress = 0.0
            root._winProgress = 1.0
            root._activeProfile = ""
            root._activeWsStyle = ""
            root.previewStatus = ""
        }

        // Phase 1: Workspace 1 slides out while Workspace 2 slides in
        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 0.0
            to: 1.0
            duration: root._wsDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._wsCurve
        }

        // Phase 2: Window popin (0.80 -> 1.0 scale + fade) using profile window curve
        NumberAnimation {
            target: root
            property: "_winProgress"
            from: 0.0
            to: 1.0
            duration: root._winDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._winCurve
        }

        PauseAnimation {
            duration: MatusMotion.durationMedium1
        }

        // Phase 3: Return to Workspace 1
        NumberAnimation {
            target: root
            property: "_wsProgress"
            from: 1.0
            to: 0.0
            duration: root._wsDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._wsCurve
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
                    color: root.effTone.surfaceContLow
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

            readonly property real pad: Math.round(root._gapsOut * 0.9) + Math.round(10 * Theming.paddingMultiplier)
            readonly property real gap: Math.round(root._gapsIn * 1.1)
            readonly property bool isVert: root._wsStyle === "slidevert" || root._wsStyle === "slidefadevert"
            readonly property bool isFade: root._wsStyle === "slidefade" || root._wsStyle === "slidefadevert"
            readonly property real travel: isVert ? height : width
            readonly property real p: root._wsProgress
            readonly property real pClamped: Math.max(0.0, Math.min(1.0, p))

            anchors.fill: parent
            clip: true

            // Workspace 1 (primary)
            Item {
                id: ws1

                width: viewport.width
                height: viewport.height
                x: viewport.isVert ? 0 : Math.round(-viewport.p * viewport.travel)
                y: viewport.isVert ? Math.round(-viewport.p * viewport.travel) : 0
                scale: viewport.isFade ? (1.0 - 0.15 * viewport.pClamped) : 1.0
                opacity: viewport.isFade ? Math.max(0.0, 1.0 - viewport.pClamped) : 1.0

                // Left active mock window
                Item {
                    id: activeWin

                    readonly property real winW: Math.max(0, (ws1.width - viewport.pad * 2 - viewport.gap) * 0.58)
                    readonly property real winH: Math.max(0, ws1.height - viewport.pad * 2)

                    x: viewport.pad
                    y: viewport.pad
                    width: winW
                    height: winH

                    RectangularShadow {
                        anchors.fill: parent
                        visible: root._shadowEnabled
                        radius: root._rounding
                        blur: root._shadowRange
                        spread: 0
                        offset: Qt.vector2d(0, 4)
                        color: Theming.withAlpha(Theming.shadow, 0.42)
                        z: -1
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root._rounding
                        color: root._borderSize > 0 ? root.effTone.acc : "transparent"
                        opacity: root._activeOpacity

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root._borderSize
                            radius: Math.max(0, root._rounding - root._borderSize)
                            color: root._blurEnabled ? Theming.withAlpha(Theming.surfaceContainerLow, Math.max(0.55, 0.92 - (root._blurSize * root._blurPasses * 0.008))) : Theming.surfaceContainerLow

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                                spacing: Math.round(6 * Theming.spacingMultiplier)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(6 * Theming.spacingMultiplier)

                                    Rectangle {
                                        width: Math.round(8 * Theming.paddingMultiplier)
                                        height: width
                                        radius: width / 2
                                        color: root.effTone.acc
                                    }

                                    MatusText {
                                        Layout.fillWidth: true
                                        text: "WS 1 · Active"
                                        color: Theming.surfaceOn
                                        size: Math.round(11 * Theming.fontMultiplier)
                                        weight: MatusText.Weight.DemiBold
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(8 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(Theming.surfaceOn, 0.14)
                                }

                                Rectangle {
                                    Layout.preferredWidth: parent.width * 0.72
                                    Layout.preferredHeight: Math.round(8 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(Theming.surfaceOn, 0.1)
                                }

                                Item {
                                    Layout.fillHeight: true
                                }
                            }
                        }
                    }
                }

                // Right inactive mock window
                Item {
                    id: inactiveWin

                    readonly property real winW: Math.max(0, (ws1.width - viewport.pad * 2 - viewport.gap) * 0.42)
                    readonly property real winH: Math.max(0, ws1.height - viewport.pad * 2)

                    x: viewport.pad + activeWin.width + viewport.gap
                    y: viewport.pad
                    width: winW
                    height: winH

                    RectangularShadow {
                        anchors.fill: parent
                        visible: root._shadowEnabled
                        radius: root._rounding
                        blur: root._shadowRange * 0.75
                        spread: 0
                        offset: Qt.vector2d(0, 3)
                        color: Theming.withAlpha(Theming.shadow, 0.3)
                        z: -1
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root._rounding
                        color: root._borderSize > 0 ? Theming.withAlpha(Theming.outlineVariant, 0.6) : "transparent"
                        opacity: root._inactiveOpacity

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root._borderSize
                            radius: Math.max(0, root._rounding - root._borderSize)
                            color: root._blurEnabled ? Theming.withAlpha(Theming.surfaceContainer, Math.max(0.5, 0.88 - (root._blurSize * root._blurPasses * 0.008))) : Theming.surfaceContainer

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                                spacing: Math.round(6 * Theming.spacingMultiplier)

                                MatusText {
                                    Layout.fillWidth: true
                                    text: "Background"
                                    color: Theming.surfaceVariantOn
                                    size: Math.round(11 * Theming.fontMultiplier)
                                    weight: MatusText.Weight.Medium
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(7 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(Theming.surfaceOn, 0.1)
                                }

                                Item {
                                    Layout.fillHeight: true
                                }
                            }
                        }
                    }
                }
            }

            // Workspace 2 (slides in from opposite edge with popin window)
            Item {
                id: ws2

                width: viewport.width
                height: viewport.height
                x: viewport.isVert ? 0 : Math.round((1.0 - viewport.p) * viewport.travel)
                y: viewport.isVert ? Math.round((1.0 - viewport.p) * viewport.travel) : 0
                scale: viewport.isFade ? (0.85 + 0.15 * viewport.pClamped) : 1.0
                opacity: viewport.isFade ? viewport.pClamped : 1.0

                // Popin mock window on Workspace 2
                Item {
                    id: popinWin

                    readonly property real winW: Math.max(0, (ws2.width - viewport.pad * 2) * 0.68)
                    readonly property real winH: Math.max(0, (ws2.height - viewport.pad * 2) * 0.82)

                    x: (ws2.width - winW) * 0.5
                    y: (ws2.height - winH) * 0.5
                    width: winW
                    height: winH
                    scale: 0.80 + 0.20 * root._winProgress
                    opacity: Math.max(0.0, Math.min(1.0, root._winProgress))

                    RectangularShadow {
                        anchors.fill: parent
                        visible: root._shadowEnabled
                        radius: root._rounding
                        blur: root._shadowRange
                        spread: 0
                        offset: Qt.vector2d(0, 4)
                        color: Theming.withAlpha(Theming.shadow, 0.42)
                        z: -1
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root._rounding
                        color: root._borderSize > 0 ? root.effTone.acc : "transparent"
                        opacity: root._activeOpacity

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root._borderSize
                            radius: Math.max(0, root._rounding - root._borderSize)
                            color: root._blurEnabled ? Theming.withAlpha(Theming.surfaceContainerLow, Math.max(0.55, 0.92 - (root._blurSize * root._blurPasses * 0.008))) : Theming.surfaceContainerLow

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(14 * Theming.paddingMultiplier)
                                spacing: Math.round(6 * Theming.spacingMultiplier)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(6 * Theming.spacingMultiplier)

                                    Rectangle {
                                        width: Math.round(8 * Theming.paddingMultiplier)
                                        height: width
                                        radius: width / 2
                                        color: root.effTone.acc
                                    }

                                    MatusText {
                                        Layout.fillWidth: true
                                        text: "WS 2 · Window Popin"
                                        color: Theming.surfaceOn
                                        size: Math.round(11 * Theming.fontMultiplier)
                                        weight: MatusText.Weight.DemiBold
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(8 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(Theming.surfaceOn, 0.14)
                                }

                                Rectangle {
                                    Layout.preferredWidth: parent.width * 0.58
                                    Layout.preferredHeight: Math.round(8 * Theming.paddingMultiplier)
                                    radius: height / 2
                                    color: Theming.withAlpha(Theming.surfaceOn, 0.1)
                                }

                                Item {
                                    Layout.fillHeight: true
                                }
                            }
                        }
                    }
                }
            }
        }

        // Top-left live preview badge
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            radius: height / 2
            color: Theming.withAlpha(Theming.surfaceContainerHighest, 0.88)
            implicitWidth: badgeRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
            implicitHeight: Math.round(26 * Theming.paddingMultiplier)

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: Math.round(6 * Theming.spacingMultiplier)

                MatusIcon {
                    text: root._animationsEnabled ? "visibility" : "motion_photos_off"
                    color: root.effTone.acc
                    font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                }

                MatusText {
                    text: {
                        if (!root._animationsEnabled)
                            return "Animations off"
                        if (root.previewStatus !== "")
                            return "Previewing " + root.previewStatus
                        return "Live preview"
                    }
                    color: Theming.surfaceOn
                    size: Math.round(11 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                }
            }
        }

        // Bottom-right play transition button
        MatusButton {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            text: root._animating ? "Playing..." : "Play"
            iconName: "play_arrow"
            size: MatusButton.Size.S
            tone: root.effTone
            active: true
            enabled: !root._animating
            onClicked: root.play("", "")
        }
    }
}

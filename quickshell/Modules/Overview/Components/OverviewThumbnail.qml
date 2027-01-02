pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property var win: null
    property var clientInfo: ({})
    property real thumbW: 100
    property real thumbH: 100
    property real targetX: 0
    property real targetY: 0
    property real progress: 0
    property bool isActive: false
    property int originX: 0
    property int originY: 0
    property bool isOnScreen: false
    property bool isSpecial: false
    property string workspaceName: ""
    property int workspaceId: -1
    property int activeWorkspaceId: -1
    property int targetWorkspaceId: -1
    property bool targetIsSpecial: false
    property string targetSpecialWsName: ""
    property bool isClosing: false
    property int screenWidth: 0
    property int screenHeight: 0
    property bool specialActive: false
    property string specialWorkspaceName: ""
    property string activatedAddress: ""
    property int windowRounding: 20
    property string hoveredAddress: ""

    property bool _windowClosing: false
    // Where the picked window will rest once the compositor finishes scrolling to it
    property real _landX: NaN
    property real _landY: NaN
    property bool _scrollLanding: false
    readonly property var _wHandle: root.win ? root.win.wayland : null

    readonly property bool _isSelected: root.activatedAddress.length > 0 && root.win && root.win.address === root.activatedAddress
    readonly property bool _isAnySelected: root.activatedAddress.length > 0
    readonly property bool _isHovered: cardHoverHandler.hovered && root._settled && !root._isAnySelected && !root.isClosing
    readonly property bool _dimmed: root.hoveredAddress.length > 0 && !!root.win && root.win.address !== root.hoveredAddress && !root._isAnySelected && !root.isClosing
    readonly property bool _showChrome: root._settled && !root._isAnySelected && !root._isReturningHome
    readonly property real _nameH: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0 : Math.round(30 * Theming.paddingMultiplier) * Math.max(0.0, (root.progress - 0.2) / 0.8)
    readonly property real _riseSeed: 0.14
    readonly property real _hoverScale: 1.02
    readonly property bool _settled: root.progress > 0.9
    readonly property real _badgeOpacity: 0.4
    readonly property real _dimmedChromeOpacity: 0.6
    readonly property real _pressScale: 0.97
    readonly property real _nudgeY: Math.round(-3 * Theming.paddingMultiplier)
    readonly property real _dimOpacity: 0.45
    readonly property real _nestX: root.screenWidth / 2
    readonly property real _nestY: root.screenHeight
    readonly property real _aspect: (root.clientInfo && root.clientInfo.size && root.clientInfo.size[0] > 0 && root.clientInfo.size[1] > 0) ? root.clientInfo.size[0] / root.clientInfo.size[1] : Math.max(root.thumbW, 1) / Math.max(root.thumbH, 1)
    readonly property real _fitScale: Math.min(root.width / root._aspect, Math.max(root.height - root._nameH, 1))
    readonly property int _effectiveTargetWs: root.targetWorkspaceId > 0 ? root.targetWorkspaceId : root.activeWorkspaceId
    readonly property int _myWsId: root.workspaceId > 0 ? root.workspaceId : ((root.clientInfo && root.clientInfo.workspace && root.clientInfo.workspace.id !== undefined) ? root.clientInfo.workspace.id : (root.win && root.win.workspace ? root.win.workspace.id : -1))
    readonly property bool _isOnTargetWorkspace: {
        if (root._isAnySelected) {
            if (root.targetIsSpecial)
                return root.isSpecial && (root.workspaceName === root.targetSpecialWsName)
            return !root.isSpecial && root._myWsId > 0 && root._myWsId === root._effectiveTargetWs
        }
        if (root.specialActive)
            return root.isSpecial && (root.specialWorkspaceName === root.workspaceName)
        return !root.specialActive && root._myWsId > 0 && root._myWsId === root.activeWorkspaceId
    }
    readonly property bool _isFullscreen: !!(root.clientInfo && (root.clientInfo.fullscreen || root.clientInfo.fullscreenMode === 1))
    readonly property real _effectiveRealRounding: root._isFullscreen ? 0 : root.windowRounding
    readonly property real _cardRadius: (root._isSelected || root._isOnTargetWorkspace) ? root._mix(Theming.radiusMd, root._effectiveRealRounding, 1.0 - root.progress) : root._mix(root._effectiveRealRounding, Theming.radiusMd, root.progress)
    readonly property bool _canCapture: root.isActive && !!root._wHandle && !root._windowClosing
    readonly property real _rawWsX: (root.clientInfo && root.clientInfo.at) ? (root.clientInfo.at[0] - root.originX) : root.targetX
    readonly property real _rawWsY: (root.clientInfo && root.clientInfo.at) ? (root.clientInfo.at[1] - root.originY) : root.targetY
    readonly property real _clientW: root.clientInfo && root.clientInfo.size ? root.clientInfo.size[0] : root.thumbW
    readonly property real _clientH: root.clientInfo && root.clientInfo.size ? root.clientInfo.size[1] : root.thumbH
    // Scrolling columns live outside the monitor: keep partially visible ones in place, park the rest just past the nearest edge
    readonly property real _normWsX: root._edgeClamp(root._rawWsX, root._clientW, root.screenWidth, root.targetX)
    readonly property real _normWsY: root._edgeClamp(root._rawWsY, root._clientH, root.screenHeight, root.targetY)
    readonly property bool _hasWorkspaceRect: (root._isOnTargetWorkspace || root._isSelected) && root.clientInfo && root.clientInfo.size && root.clientInfo.size[0] > 0
    readonly property bool _isReturningHome: root.isClosing && (root._isOnTargetWorkspace || root._isSelected)
    readonly property real _wsX: root._hasWorkspaceRect ? (root._isSelected && !isNaN(root._landX) ? root._landX : root._normWsX) : root.targetX
    readonly property real _wsY: root._hasWorkspaceRect ? (root._isSelected && !isNaN(root._landY) ? root._landY : root._normWsY) : root.targetY
    readonly property real _wsW: root._hasWorkspaceRect ? Math.max(root.clientInfo.size[0], 50) : root.thumbW
    readonly property real _wsH: root._hasWorkspaceRect ? Math.max(root.clientInfo.size[1], 50) : root.thumbH
    readonly property string _clientClass: root.clientInfo && root.clientInfo.class ? root.clientInfo.class : (root.win && root.win.class ? root.win.class : "")
    readonly property string _windowTitle: root.clientInfo && root.clientInfo.title ? root.clientInfo.title : (root.win && root.win.title ? root.win.title : "")
    readonly property url _appIconUrl: {
        if (!root._clientClass)
            return ""
        const entry = DesktopEntries.heuristicLookup(root._clientClass)
        const resolved = MatusIconThemeService.resolve(entry?.icon || "", root._clientClass)
        if (resolved !== "")
            return resolved
        return Quickshell.iconPath(root._clientClass.toLowerCase(), true)
    }

    signal activated(string address, int targetWs, bool isSpecial, string specialWsName, bool isScrollingLayout)
    signal closeRequested
    signal hoverChanged(string address, bool hovered)

    function _edgeClamp(raw: real, size: real, extent: real, fallback: real): real {
        if (extent <= 0)
            return fallback
        if (raw + size > 0 && raw < extent)
            return raw
        return raw < 0 ? -size : extent
    }

    function _mix(from: real, to: real, t: real): real {
        return from + (to - from) * t
    }

    function _landing(raw: real, size: real, extent: real): real {
        if (extent <= 0 || (raw >= 0 && raw + size <= extent))
            return raw
        return (extent - size) / 2
    }

    function _activateWindow(): void {
        if (!root.win)
            return
        root._landX = root._landing(root._rawWsX, root._clientW, root.screenWidth)
        root._landY = root._landing(root._rawWsY, root._clientH, root.screenHeight)
        root._scrollLanding = root._landX !== root._rawWsX || root._landY !== root._rawWsY
        const targetWs = root._myWsId
        root.activated(root.win.address, targetWs, root.isSpecial, root.workspaceName, root._scrollLanding)
        if (root.isSpecial) {
            const cleanName = root.workspaceName.replace(/^special:/, "")
            if (!root.specialActive || root.specialWorkspaceName !== root.workspaceName)
                Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"" + cleanName + "\")")
        } else {
            if (root.specialActive && root.specialWorkspaceName) {
                const activeCleanName = root.specialWorkspaceName.replace(/^special:/, "")
                Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"" + activeCleanName + "\")")
            }
            if (targetWs > 0 && targetWs !== root.activeWorkspaceId)
                Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + targetWs + "\" })")
        }
        if (root.win.activate)
            root.win.activate()
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:0x" + root.win.address + "\" })")
        Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = 'top' })")
    }

    onActivatedAddressChanged: {
        if (root.activatedAddress.length === 0) {
            root._landX = NaN
            root._landY = NaN
            root._scrollLanding = false
        }
    }

    Component.onDestruction: {
        if (root.win)
            root.hoverChanged(root.win.address, false)
    }

    x: root._hasWorkspaceRect ? root._mix(root._wsX, root.targetX, root.progress) : root._mix(root._nestX - root.thumbW / 2, root.targetX, root.progress)
    y: root._hasWorkspaceRect ? root._mix(root._wsY, root.targetY, root.progress) : root._mix(root._nestY - root.thumbH / 2, root.targetY, root.progress)
    scale: !root._hasWorkspaceRect ? root._mix(root._riseSeed, 1.0, root.progress) : 1.0
    transformOrigin: Item.Center
    width: root._hasWorkspaceRect ? root._mix(root._wsW, root.thumbW, root.progress) : root.thumbW
    height: root._hasWorkspaceRect ? root._mix(root._wsH, root.thumbH, root.progress) : root.thumbH
    opacity: (root._isOnTargetWorkspace || root._isSelected) ? 1.0 : Math.max(0.0, Math.min(1.0, root.progress * 3.0 - 0.15))
    z: root._isSelected ? 10 : (root._isHovered ? 5 : 1)
    visible: (!!root._wHandle || !!root.win) && opacity > 0.001

    // Interactive card wrapper
    Item {
        id: cardWrapper

        anchors.fill: parent
        scale: cardMouseArea.containsPress ? root._pressScale : (root._isHovered ? root._hoverScale : 1.0)
        transformOrigin: Item.Center

        transform: Translate {
            y: cardMouseArea.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (root._isHovered ? root._nudgeY : 0)

            Behavior on y {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        HoverHandler {
            id: cardHoverHandler

            enabled: root._settled && !root._isAnySelected && !root.isClosing
            onHoveredChanged: {
                if (root.win)
                    root.hoverChanged(root.win.address, hovered)
            }
        }

        Rectangle {
            anchors.fill: cardContainer
            radius: cardContainer.radius
            color: "transparent"

            MatusShellShadow {
                active: !root._isSelected && !root._isAnySelected && !root._isReturningHome
            }
        }

        ClippingRectangle {
            id: cardContainer

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(0, (parent.height - root._nameH - height) / 2)
            width: Math.round(root._fitScale * root._aspect)
            height: Math.round(root._fitScale)
            radius: Math.round(root._cardRadius)
            color: Theming.surfaceContainer

            // Live window capture (stays live through the close flight)
            ScreencopyView {
                id: screencopy

                anchors.fill: parent
                captureSource: root._canCapture ? root._wHandle : null
                live: root._canCapture && (!root.isClosing || (root._isReturningHome && !root._scrollLanding) || !screencopy.hasContent)
                paintCursor: false
            }

            // Fallback when screencopy is unmapped
            Item {
                anchors.fill: parent
                visible: !root._canCapture || !screencopy.hasContent

                AppIconBadge {
                    anchors.centerIn: parent
                    iconSize: Math.round(48 * Theming.fontMultiplier)
                    opacity: root._badgeOpacity
                }
            }

            // Dim everything that is not the hovered card
            Rectangle {
                anchors.fill: parent
                color: Theming.shadow
                opacity: root._dimmed ? root._dimOpacity * root.progress : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.SlowEffects
                    }
                }
            }

            MouseArea {
                id: cardMouseArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                enabled: root.progress > 0.05 && root.activatedAddress.length === 0

                onClicked: root._activateWindow()
            }
        }

        // Close button overlaying the window
        MatusIconButton {
            id: closeBtn

            anchors.top: cardContainer.top
            anchors.right: cardContainer.right
            anchors.margins: Math.round(8 * Theming.paddingMultiplier)
            buttonSize: Math.round(26 * Theming.paddingMultiplier)
            iconSize: Theming.iconSizeSm
            iconName: "close"
            engage: MatusIconButton.Engage.Morph
            morphShape: MaterialShape.Shape.Circle
            bgColor: Theming.primaryContainer
            hoverColor: Theming.primaryContainer
            iconColor: Theming.primaryContainerOn
            hoverIconColor: Theming.primaryContainerOn
            enabled: root._showChrome && root._isHovered
            opacity: enabled ? 1.0 : 0.0
            scale: enabled ? 1.0 : 0.7
            visible: opacity > 0.01

            onClicked: {
                if (!root.win || root._windowClosing)
                    return
                root._windowClosing = true
                windowCloseTimer.address = root.win.address
                windowCloseTimer.start()
            }

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Icon and title below the window
        Row {
            anchors.top: cardContainer.bottom
            anchors.topMargin: Math.round(6 * Theming.paddingMultiplier)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theming.spacingSm
            opacity: root._showChrome ? (root._dimmed ? root._dimmedChromeOpacity : 1.0) : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.SlowEffects
                }
            }

            AppIconBadge {
                anchors.verticalCenter: parent.verticalCenter
                iconSize: Theming.iconSizeSm
            }

            MatusText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.width - Theming.iconSizeSm - Theming.spacingSm)
                text: root._windowTitle
                elide: Text.ElideRight
                size: Theming.fontSizeSmall
                color: Theming.surfaceOn
            }
        }

        // Delay window close so screencopy tears down cleanly first
        Timer {
            id: windowCloseTimer

            property string address: ""

            interval: MatusMotion.durationShort2
            onTriggered: Hyprland.dispatch("hl.dsp.window.close({ window = \"address:0x" + address + "\" })")
        }
    }

    component AppIconBadge: Item {
        property real iconSize: Theming.iconSizeSm

        width: iconSize
        height: iconSize

        Image {
            id: appIconImg

            anchors.fill: parent
            source: root._appIconUrl
            sourceSize: Qt.size(parent.width, parent.height)
            asynchronous: true
            cache: false
            visible: status === Image.Ready
        }

        MatusIcon {
            anchors.centerIn: parent
            text: "web_asset"
            font.pixelSize: parent.iconSize
            color: Theming.surfaceVariantOn
            visible: appIconImg.status !== Image.Ready
        }
    }
}

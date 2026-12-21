pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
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

    property bool _windowClosing: false
    readonly property var _wHandle: root.win ? root.win.wayland : null
    readonly property bool _nudgeOnHover: true
    readonly property real _hoverScale: 1.025
    readonly property real _pressScale: 0.98
    readonly property real _nudgeY: Math.round(-3 * Theming.paddingMultiplier)

    readonly property bool _isSelected: root.activatedAddress.length > 0 && root.win && root.win.address === root.activatedAddress
    readonly property bool _isAnySelected: root.activatedAddress.length > 0
    readonly property bool _isHovered: root._nudgeOnHover && cardHoverHandler.hovered && root.progress > 0.9 && !root._isAnySelected && !root.isClosing
    readonly property bool _isPressed: root._nudgeOnHover && cardMouseArea.containsPress && root.progress > 0.9 && !root._isAnySelected && !root.isClosing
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
    readonly property real _normWsX: {
        if (root._rawWsX >= 0 && root._rawWsX < root.screenWidth)
            return root._rawWsX
        if (root.screenWidth > 0)
            return Math.max(0, Math.min(root.screenWidth - (root.clientInfo.size ? root.clientInfo.size[0] : root.thumbW), ((root._rawWsX % root.screenWidth) + root.screenWidth) % root.screenWidth))
        return root.targetX
    }
    readonly property real _normWsY: {
        if (root._rawWsY >= 0 && root._rawWsY < root.screenHeight)
            return root._rawWsY
        if (root.screenHeight > 0)
            return Math.max(0, Math.min(root.screenHeight - (root.clientInfo.size ? root.clientInfo.size[1] : root.thumbH), ((root._rawWsY % root.screenHeight) + root.screenHeight) % root.screenHeight))
        return root.targetY
    }
    readonly property bool _hasWorkspaceRect: (root._isOnTargetWorkspace || root._isSelected) && root.clientInfo && root.clientInfo.size && root.clientInfo.size[0] > 0
    readonly property bool _isReturningHome: root.isClosing && (root._isOnTargetWorkspace || root._isSelected)
    readonly property real _wsX: root._hasWorkspaceRect ? (root._normWsX >= 0 ? root._normWsX : Math.max(0, (root.screenWidth - (root.clientInfo.size ? root.clientInfo.size[0] : root.thumbW)) / 2)) : root.targetX
    readonly property real _wsY: root._hasWorkspaceRect ? (root._normWsY >= 0 ? root._normWsY : Math.max(0, (root.screenHeight - (root.clientInfo.size ? root.clientInfo.size[1] : root.thumbH)) / 2)) : root.targetY
    readonly property real _wsW: root._hasWorkspaceRect ? Math.max(root.clientInfo.size[0], 50) : root.thumbW
    readonly property real _wsH: root._hasWorkspaceRect ? Math.max(root.clientInfo.size[1], 50) : root.thumbH
    readonly property string _clientClass: root.clientInfo && root.clientInfo.class ? root.clientInfo.class : (root.win && root.win.class ? root.win.class : "")
    readonly property string _windowTitle: root.clientInfo && root.clientInfo.title ? root.clientInfo.title : (root.win && root.win.title ? root.win.title : "")
    readonly property url _appIconUrl: {
        if (!root._clientClass)
            return ""
        const entry = DesktopEntries.heuristicLookup(root._clientClass)
        if (entry && entry.icon)
            return Quickshell.iconPath(entry.icon)
        return Quickshell.iconPath(root._clientClass.toLowerCase())
    }

    signal activated(string address, int targetWs, bool isSpecial, string specialWsName)
    signal closeRequested

    function _mix(from: real, to: real, t: real): real {
        return from + (to - from) * t
    }

    function _activateWindow(): void {
        if (!root.win)
            return
        const targetWs = root._myWsId > 0 ? root._myWsId : ((root.clientInfo && root.clientInfo.workspace && root.clientInfo.workspace.id !== undefined) ? root.clientInfo.workspace.id : (root.win.workspace ? root.win.workspace.id : -1))
        root.activated(root.win.address, targetWs, root.isSpecial, root.workspaceName)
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

    x: root._hasWorkspaceRect ? root._mix(root._wsX, root.targetX, root.progress) : root.targetX
    y: root._hasWorkspaceRect ? root._mix(root._wsY, root.targetY, root.progress) : root.targetY
    width: root._hasWorkspaceRect ? root._mix(root._wsW, root.thumbW, root.progress) : root.thumbW
    height: root._hasWorkspaceRect ? root._mix(root._wsH, root.thumbH, root.progress) : root.thumbH
    opacity: (root._isOnTargetWorkspace || root._isSelected) ? 1.0 : root._mix(0.0, 1.0, root.progress)
    z: root._isSelected ? 10 : (root._isHovered ? 5 : 1)
    visible: (!!root._wHandle || !!root.win) && opacity > 0.001

    // Interactive card wrapper
    Item {
        id: cardWrapper

        anchors.fill: parent
        scale: root._isPressed ? root._pressScale : (root._isHovered ? root._hoverScale : 1.0)
        transformOrigin: Item.Center

        transform: Translate {
            y: root._isPressed ? Math.round(1 * Theming.paddingMultiplier) : (root._isHovered ? root._nudgeY : 0)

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

            enabled: root.progress > 0.9 && !root._isAnySelected && !root.isClosing
        }

        RectangularShadow {
            anchors.fill: cardContainer
            radius: Math.round(root._cardRadius)
            color: Theming.withAlpha(Theming.shadow, (root._isHovered ? 0.6 : 0.45) * root.progress)
            blur: Math.round((root._isHovered ? 24 : 18) * root.progress)
            spread: 0
            visible: root.isActive && root.progress > 0.1 && !root._isAnySelected

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        ClippingRectangle {
            id: cardContainer

            anchors.fill: parent
            radius: Math.round(root._cardRadius)
            color: Theming.surfaceContainer
            border.width: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0 : (root._isHovered ? 2 : (root.progress > 0.08 ? 1 : 0))
            border.color: (root._isSelected || root._isAnySelected || root._isReturningHome) ? "transparent" : (root._isHovered ? Theming.primary : Theming.withAlpha(Theming.outlineVariant, 0.4 * root.progress))

            Behavior on border.color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            // Live window capture (freezes during close flight)
            ScreencopyView {
                id: screencopy

                anchors.fill: parent
                anchors.topMargin: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0 : Math.round(headerBar.height * root.progress)
                anchors.margins: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0 : (root.progress > 0.08 ? 1 : 0)
                captureSource: root._canCapture ? root._wHandle : null
                live: root._canCapture && (!root.isClosing || !screencopy.hasContent)
                paintCursor: false
            }

            // Fallback when screencopy is unmapped
            Item {
                anchors.fill: parent
                anchors.topMargin: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0 : Math.round(headerBar.height * root.progress)
                visible: !root._canCapture || !screencopy.hasContent

                Column {
                    anchors.centerIn: parent
                    spacing: Theming.spacingSm

                    AppIconBadge {
                        anchors.horizontalCenter: parent.horizontalCenter
                        iconSize: Math.round(48 * Theming.fontMultiplier)
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root._clientClass.length > 0 ? root._clientClass : root._windowTitle
                        size: Theming.fontSizeSmall
                        color: Theming.surfaceVariantOn
                    }
                }
            }

            // Header bar
            Rectangle {
                id: headerBar

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.round(30 * Theming.paddingMultiplier)
                color: root._isHovered ? Theming.withAlpha(Theming.surfaceContainerHigh, 0.95) : Theming.withAlpha(Theming.surfaceContainer, 0.9)
                opacity: (root._isSelected || root._isAnySelected || root._isReturningHome) ? 0.0 : Math.max(0.0, (root.progress - 0.2) / 0.8)
                visible: opacity > 0.001

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: Theming.spacingSm
                    anchors.right: closeBtn.left
                    anchors.rightMargin: Theming.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theming.spacingSm

                    AppIconBadge {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: Theming.iconSizeSm
                    }

                    MatusText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Theming.iconSizeSm - Theming.spacingSm
                        text: root._windowTitle
                        elide: Text.ElideRight
                        size: Theming.fontSizeSmall
                        color: Theming.surfaceOn
                    }
                }

                // Close button
                MatusIconButton {
                    id: closeBtn

                    anchors.right: parent.right
                    anchors.rightMargin: Theming.spacingXs
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: "close"
                    flat: true
                    hoverColor: Theming.withAlpha(Theming.error, 0.2)
                    iconColor: Theming.surfaceVariantOn
                    hoverIconColor: Theming.error
                    enabled: root.progress > 0.5 && root.activatedAddress.length === 0

                    onClicked: {
                        if (!root.win || root._windowClosing)
                            return
                        root._windowClosing = true
                        windowCloseTimer.address = root.win.address
                        windowCloseTimer.start()
                    }
                }
            }

            // Delay window close so screencopy tears down cleanly first
            Timer {
                id: windowCloseTimer

                property string address: ""

                interval: MatusMotion.durationShort2
                onTriggered: Hyprland.dispatch("hl.dsp.window.close({ window = \"address:0x" + address + "\" })")
            }

            MouseArea {
                id: cardMouseArea

                anchors.fill: parent
                anchors.topMargin: Math.round(headerBar.height * root.progress)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                enabled: root.progress > 0.05 && root.activatedAddress.length === 0

                onClicked: root._activateWindow()
            }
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

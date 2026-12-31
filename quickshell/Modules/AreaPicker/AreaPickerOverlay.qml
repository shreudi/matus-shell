pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Shared per-screen area/fullscreen selector overlay for snip and recording.
PanelWindow {
    id: root

    property var host: null
    property bool freezeFrame: false
    property string windowNamespace: "matushell:snip"
    property int activeTool: root.freezeFrame ? MatusOverlays.AreaTool.Screenshot : MatusOverlays.AreaTool.Record
    property int pickerMode: 0 // 0 = Area, 1 = Fullscreen

    readonly property var _monitor: Hyprland.monitorFor(root.screen)
    readonly property string _monitorName: root._monitor ? root._monitor.name : ""
    readonly property real _monitorScale: root._monitor ? root._monitor.scale : 1

    property var _clients: []
    property bool _onClient: false
    property var _activeClient: null
    property real _startX: 0
    property real _startY: 0

    // Exact crop coordinates (never animated)
    property real _targetX: 0
    property real _targetY: 0
    property real _targetW: 0
    property real _targetH: 0

    // Animated coordinates for shader cutout and border
    property real _animX: root._targetX
    property real _animY: root._targetY
    property real _animW: root._targetW
    property real _animH: root._targetH

    property int _hoveredIndex: -1
    readonly property real _hoverTargetIndex: root._hoveredIndex >= 0 ? root._hoveredIndex : root.pickerMode

    property real _activeLead: root.pickerMode
    property real _activeFollow: root.pickerMode
    property real _hoverLead: root._hoverTargetIndex
    property real _hoverFollow: root._hoverTargetIndex

    readonly property int _tabWidth: Math.round(136 * Theming.paddingMultiplier)
    readonly property int _tabHeight: Math.round(38 * Theming.paddingMultiplier)
    readonly property int _tabSpacing: Math.round(6 * Theming.spacingMultiplier)
    readonly property int _pillPadding: Math.round(5 * Theming.paddingMultiplier)

    signal confirmed(var screenItem, string monitorName, int cropX, int cropY, int cropWidth, int cropHeight, int globalX, int globalY, var win)
    signal cancelled

    function _pillX(lead: real, follow: real): real {
        return root._pillPadding + Math.min(lead, follow) * (root._tabWidth + root._tabSpacing)
    }

    function _pillWidth(lead: real, follow: real): real {
        return Math.abs(lead - follow) * (root._tabWidth + root._tabSpacing) + root._tabWidth
    }

    function _refreshClients(): void {
        if (!root._monitor) {
            root._clients = []
            return
        }

        const mon = root._monitor
        const spWs = (mon.lastIpcObject && mon.lastIpcObject.specialWorkspace) ? mon.lastIpcObject.specialWorkspace : null
        const activeWsId = (spWs && spWs.name && spWs.name.length > 0) ? spWs.id : ((mon.activeWorkspace && mon.activeWorkspace.id !== undefined) ? mon.activeWorkspace.id : (mon.lastIpcObject && mon.lastIpcObject.activeWorkspace ? mon.lastIpcObject.activeWorkspace.id : -1))

        const mx0 = (mon.lastIpcObject && mon.lastIpcObject.x !== undefined) ? mon.lastIpcObject.x : root.screen.x
        const my0 = (mon.lastIpcObject && mon.lastIpcObject.y !== undefined) ? mon.lastIpcObject.y : root.screen.y

        const toplevels = Hyprland.toplevels
        if (!toplevels) {
            root._clients = []
            return
        }

        const all = (typeof toplevels.values === "function") ? Array.from(toplevels.values()) : (toplevels.values ? Array.from(toplevels.values) : [])
        const list = []
        for (let i = 0; i < all.length; i++) {
            const w = all[i]
            if (!w || !w.lastIpcObject)
                continue
            const ipc = w.lastIpcObject
            if (ipc.mapped === false || ipc.hidden === true)
                continue
            if (!ipc.at || !ipc.size)
                continue
            if (w.monitor && w.monitor.name && mon.name && w.monitor.name !== mon.name)
                continue
            const winWsId = w.workspace ? w.workspace.id : (ipc.workspace ? ipc.workspace.id : -1)
            if (activeWsId !== -1 && winWsId !== activeWsId && !ipc.pinned)
                continue
            list.push({
                x: ipc.at[0] - mx0,
                y: ipc.at[1] - my0,
                w: ipc.size[0],
                h: ipc.size[1],
                floating: ipc.floating ? 1 : 0,
                pinned: ipc.pinned ? 1 : 0,
                fullscreen: ipc.fullscreen || 0,
                focusId: ipc.focusHistoryID !== undefined ? ipc.focusHistoryID : 999,
                clientClass: ipc.class || "",
                title: ipc.title || w.title || "",
                at: ipc.at,
                size: ipc.size
            })
        }

        list.sort(function (a, b) {
            if (b.pinned !== a.pinned)
                return b.pinned - a.pinned
            if (b.fullscreen !== a.fullscreen)
                return b.fullscreen - a.fullscreen
            if (b.floating !== a.floating)
                return b.floating - a.floating
            return a.focusId - b.focusId
        })
        root._clients = list
    }

    function _setMode(mode: int): void {
        root.pickerMode = mode
        if (root.host) {
            if (mode === 1) {
                root.host.currentMode = 2
            } else if (root.host.currentMode === 2) {
                root.host.currentMode = 0
            }
        }
        if (mode === 1) {
            root._onClient = false
            root._activeClient = null
            root._targetX = 0
            root._targetY = 0
            root._targetW = root.width
            root._targetH = root.height
        } else {
            root._refreshClients()
            root._checkClientRects(inputArea.mouseX, inputArea.mouseY)
        }
    }

    function _checkClientRects(x: real, y: real): void {
        if (root.pickerMode === 1)
            return
        for (let i = 0; i < root._clients.length; i++) {
            const c = root._clients[i]
            if (x >= c.x && y >= c.y && x < c.x + c.w && y < c.y + c.h) {
                root._onClient = true
                root._activeClient = c
                root._targetX = c.x
                root._targetY = c.y
                root._targetW = c.w
                root._targetH = c.h
                return
            }
        }

        root._onClient = false
        root._activeClient = null
        if (!inputArea.pressed) {
            root._targetX = x
            root._targetY = y
            root._targetW = 0
            root._targetH = 0
        }
    }

    visible: root.host !== null && root.host.isOpen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: root.windowNamespace
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.visible && !(root.host !== null && root.host.closing) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: root.host !== null && root.host.closing ? emptyRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onPickerModeChanged: {
        _activeLead = root.pickerMode
        _activeFollow = root.pickerMode
    }

    on_HoverTargetIndexChanged: {
        _hoverLead = root._hoverTargetIndex
        _hoverFollow = root._hoverTargetIndex
    }

    onVisibleChanged: {
        if (root.visible) {
            fadeRoot.forceActiveFocus()
            Hyprland.refreshToplevels()
            const initMode = (root.host && (root.host.currentMode === 2 || root.host.currentMode === 3)) ? 1 : 0
            root._setMode(initMode)
        }
    }

    Behavior on _activeLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _activeFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _hoverLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _hoverFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _animX {
        enabled: !inputArea.pressed && root.pickerMode === 0

        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on _animY {
        enabled: !inputArea.pressed && root.pickerMode === 0

        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on _animW {
        enabled: !inputArea.pressed && root.pickerMode === 0

        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on _animH {
        enabled: !inputArea.pressed && root.pickerMode === 0

        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    Connections {
        function onRawEvent(event) {
            if (!root.visible || root.pickerMode !== 0)
                return
            if (event.name === "openwindow" || event.name === "closewindow" || event.name === "movewindowv2" || event.name === "fullscreen" || event.name === "activewindowv2") {
                Hyprland.refreshToplevels()
                root._refreshClients()
            }
        }

        target: Hyprland
    }

    Region {
        id: emptyRegion
    }

    // Fade wrapper
    Item {
        id: fadeRoot

        anchors.fill: parent
        focus: true
        opacity: (root.host !== null && root.host.isOpen && (!root.freezeFrame || freezeFrameItem.hasContent) && !root.host.closing) ? 1 : 0

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                root.cancelled()
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_R || event.key === Qt.Key_A) {
                root._setMode(0)
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_F) {
                root._setMode(1)
                event.accepted = true
                return
            }
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        // Freeze-frame background
        ScreencopyView {
            id: freezeFrameItem

            anchors.fill: parent
            captureSource: (root.freezeFrame && root.host !== null && root.host.isOpen) ? root.screen : null
            live: false
        }

        // Dim scrim with rounded selection cutout
        ShaderEffect {
            property real widthPx: root.width
            property real heightPx: root.height
            property real selX: root._animX
            property real selY: root._animY
            property real selW: root._animW
            property real selH: root._animH
            property real selRadius: Theming.radiusSm
            property vector4d dimCol: Qt.vector4d(Theming.scrim.r, Theming.scrim.g, Theming.scrim.b, Theming.opacityScrim)

            anchors.fill: parent
            blending: true
            fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/snipdim.frag.qsb")
            opacity: root.pickerMode === 0 ? 1 : 0

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Vertical crosshair line
        Rectangle {
            z: 90
            visible: inputArea.containsMouse && root.pickerMode === 0 && (root.host === null || !root.host.closing)
            opacity: 0.25
            x: inputArea.mouseX
            y: 0
            width: 1
            height: root.height
            color: Theming.primary
        }

        // Horizontal crosshair line
        Rectangle {
            z: 90
            visible: inputArea.containsMouse && root.pickerMode === 0 && (root.host === null || !root.host.closing)
            opacity: 0.25
            x: 0
            y: inputArea.mouseY
            width: root.width
            height: 1
            color: Theming.primary
        }

        // Dashed selection border and badges
        Shape {
            id: selectionBorder

            readonly property int borderWidth: 2

            x: root._animX - borderWidth
            y: root._animY - borderWidth
            width: root._animW + borderWidth * 2
            height: root._animH + borderWidth * 2
            visible: (root.pickerMode === 1) || (root._animW > 2 && root._animH > 2 && (root._onClient || inputArea.pressed))

            ShapePath {
                strokeWidth: selectionBorder.borderWidth
                strokeColor: Theming.primary
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2, 3]

                PathRectangle {
                    x: selectionBorder.borderWidth / 2
                    y: selectionBorder.borderWidth / 2
                    width: root._animW + selectionBorder.borderWidth
                    height: root._animH + selectionBorder.borderWidth
                    radius: root.pickerMode === 1 ? 0 : Theming.radiusSm
                }
            }

            // Window class/title chip
            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: selectionBorder.borderWidth
                anchors.bottom: parent.top
                anchors.bottomMargin: 6 * Theming.spacingMultiplier - selectionBorder.borderWidth
                implicitWidth: titleText.implicitWidth + 16 * Theming.paddingMultiplier
                implicitHeight: titleText.implicitHeight + 8 * Theming.paddingMultiplier
                radius: Theming.radiusSm
                color: Theming.primary
                visible: root.pickerMode === 0 && root._activeClient !== null && (root._activeClient.clientClass || root._activeClient.title) !== ""

                MatusText {
                    id: titleText

                    anchors.centerIn: parent
                    text: root._activeClient ? (root._activeClient.clientClass || root._activeClient.title) : ""
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.DemiBold
                    color: Theming.primaryOn
                }
            }

            // Dimension badge
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: selectionBorder.borderWidth
                anchors.bottom: parent.top
                anchors.bottomMargin: 6 * Theming.spacingMultiplier - selectionBorder.borderWidth
                implicitWidth: dimText.implicitWidth + 16 * Theming.paddingMultiplier
                implicitHeight: dimText.implicitHeight + 8 * Theming.paddingMultiplier
                radius: Theming.radiusSm
                color: Theming.primary
                visible: root._animW > 16 && root._animH > 16

                MatusText {
                    id: dimText

                    anchors.centerIn: parent
                    text: (root.pickerMode === 1 ? "Fullscreen " : "") + Math.round(root._targetW) + " × " + Math.round(root._targetH)
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.DemiBold
                    color: Theming.primaryOn
                }
            }
        }

        // Fullscreen pointer input
        MouseArea {
            id: inputArea

            anchors.fill: parent
            hoverEnabled: true
            enabled: root.host !== null && !root.host.closing && (!root.freezeFrame || freezeFrameItem.hasContent)
            cursorShape: Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPressed: function (mouse) {
                if (mouse.button === Qt.RightButton) {
                    root.cancelled()
                    return
                }
                if (root.pickerMode === 0) {
                    root._startX = mouse.x
                    root._startY = mouse.y
                    if (!root._onClient) {
                        root._targetX = mouse.x
                        root._targetY = mouse.y
                        root._targetW = 0
                        root._targetH = 0
                    }
                }
            }

            onPositionChanged: function (mouse) {
                if (root.pickerMode === 1)
                    return
                if (pressed) {
                    const dx = Math.abs(mouse.x - root._startX)
                    const dy = Math.abs(mouse.y - root._startY)
                    if (dx > 4 || dy > 4 || !root._onClient) {
                        root._onClient = false
                        root._activeClient = null
                        root._targetX = Math.min(root._startX, mouse.x)
                        root._targetY = Math.min(root._startY, mouse.y)
                        root._targetW = Math.abs(mouse.x - root._startX)
                        root._targetH = Math.abs(mouse.y - root._startY)
                    }
                } else {
                    root._checkClientRects(mouse.x, mouse.y)
                }
            }

            onReleased: function (mouse) {
                if (mouse.button === Qt.RightButton)
                    return
                if (root.pickerMode === 1) {
                    const fullW = Math.round(root.width * root._monitorScale)
                    const fullH = Math.round(root.height * root._monitorScale)
                    const mx0 = (root._monitor && root._monitor.lastIpcObject) ? root._monitor.lastIpcObject.x : 0
                    const my0 = (root._monitor && root._monitor.lastIpcObject) ? root._monitor.lastIpcObject.y : 0
                    root.confirmed(root.screen, root._monitorName, 0, 0, fullW, fullH, mx0, my0, null)
                    return
                }

                const scale = root._monitorScale
                let cropX = Math.max(0, Math.round(root._targetX * scale))
                let cropY = Math.max(0, Math.round(root._targetY * scale))
                let cropWidth = Math.round(root._targetW * scale)
                let cropHeight = Math.round(root._targetH * scale)

                const maxW = Math.round(root.width * scale)
                const maxH = Math.round(root.height * scale)
                cropWidth = Math.min(cropWidth, maxW - cropX)
                cropHeight = Math.min(cropHeight, maxH - cropY)

                if (cropWidth < 8 || cropHeight < 8)
                    return
                const mx0 = (root._monitor && root._monitor.lastIpcObject) ? root._monitor.lastIpcObject.x : 0
                const my0 = (root._monitor && root._monitor.lastIpcObject) ? root._monitor.lastIpcObject.y : 0
                const globalX = Math.round(mx0 + root._targetX)
                const globalY = Math.round(my0 + root._targetY)

                root.confirmed(root.screen, root._monitorName, cropX, cropY, cropWidth, cropHeight, globalX, globalY, root._activeClient)
            }
        }

        // Bottom mode pill and tool switcher FAB
        Item {
            id: bottomControls

            z: 100
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 24 * Theming.spacingMultiplier
            implicitWidth: pill.implicitWidth + Theming.spacingLg + fabMenu.implicitWidth
            implicitHeight: Math.max(pill.implicitHeight, fabMenu.implicitHeight)

            // Mode pill
            Item {
                id: pill

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: root._pillPadding * 2 + root._tabWidth * 2 + root._tabSpacing
                implicitHeight: root._pillPadding * 2 + root._tabHeight

                Rectangle {
                    anchors.fill: parent
                    radius: Theming.radiusPill
                    color: Theming.surfaceContainer
                }

                Rectangle {
                    id: hoverPill

                    x: Math.round(root._pillX(root._hoverLead, root._hoverFollow))
                    y: root._pillPadding
                    width: Math.round(root._pillWidth(root._hoverLead, root._hoverFollow))
                    height: root._tabHeight
                    radius: height / 2
                    color: Theming.withAlpha(Theming.primary, 0.12)
                    opacity: root._hoveredIndex >= 0 ? 1 : 0

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                Rectangle {
                    id: activePill

                    x: Math.round(root._pillX(root._activeLead, root._activeFollow))
                    y: root._pillPadding
                    width: Math.round(root._pillWidth(root._activeLead, root._activeFollow))
                    height: root._tabHeight
                    radius: height / 2
                    color: Theming.primaryContainer
                }

                Row {
                    id: tabRow

                    x: root._pillPadding
                    y: root._pillPadding
                    spacing: root._tabSpacing

                    ModeTab {
                        iconName: "crop"
                        label: "Area"
                        key: "R"
                        shape: MaterialShape.Shape.Cookie4Sided
                        activeTab: root.pickerMode === 0
                        onActivated: root._setMode(0)
                        onHoverChanged: function (isHov) {
                            root._hoveredIndex = isHov ? 0 : (root._hoveredIndex === 0 ? -1 : root._hoveredIndex)
                        }
                    }

                    ModeTab {
                        iconName: "fullscreen"
                        label: "Fullscreen"
                        key: "F"
                        shape: MaterialShape.Shape.VerySunny
                        activeTab: root.pickerMode === 1
                        onActivated: root._setMode(1)
                        onHoverChanged: function (isHov) {
                            root._hoveredIndex = isHov ? 1 : (root._hoveredIndex === 1 ? -1 : root._hoveredIndex)
                        }
                    }
                }
            }

            // Tool switcher FAB menu
            MatusFabMenu {
                id: fabMenu

                anchors.left: pill.right
                anchors.leftMargin: Theming.spacingLg
                anchors.verticalCenter: parent.verticalCenter
                iconName: (root.activeTool >= 0 && root.activeTool < model.length) ? model[root.activeTool].icon : "photo_camera"
                fabSize: Math.round(52 * Theming.paddingMultiplier)
                itemHeight: Math.round(44 * Theming.paddingMultiplier)
                buttonSize: MatusButton.Size.L
                restShape: MaterialShape.Shape.Circle
                morphShape: MaterialShape.Shape.Square

                model: [
                    {
                        icon: "photo_camera",
                        label: "Screenshot"
                    },
                    {
                        icon: "videocam",
                        label: "Screen Recording"
                    },
                    {
                        icon: "colorize",
                        label: "Color Picker"
                    },
                    {
                        icon: "document_scanner",
                        label: "Capture Text"
                    }
                ]

                onSelected: function (index) {
                    if (index !== root.activeTool) {
                        root.host.closeInstant()
                        MatusOverlays.requestToolSwitch(index)
                    }
                }
            }
        }
    }

    component ModeTab: Item {
        id: tab

        property string iconName: ""
        property string label: ""
        property string key: ""
        property int shape: MaterialShape.Shape.Circle
        property bool activeTab: false
        readonly property bool _isHovered: tabMa.containsMouse

        signal activated
        signal hoverChanged(bool hovered)

        width: root._tabWidth
        height: root._tabHeight

        on_IsHoveredChanged: tab.hoverChanged(tab._isHovered)

        RowLayout {
            anchors.centerIn: parent
            spacing: Theming.spacingSm

            Item {
                implicitWidth: Math.round(24 * Theming.paddingMultiplier)
                implicitHeight: Math.round(24 * Theming.paddingMultiplier)

                MaterialShape {
                    anchors.centerIn: parent
                    implicitSize: parent.width
                    shape: tab.shape
                    scale: tab.activeTab ? 1.0 : 0.0
                    color: Theming.primaryContainerOn
                    opacity: tab.activeTab ? 0.18 : 0.0

                    Behavior on scale {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: tab.iconName
                    color: tab.activeTab ? Theming.primaryContainerOn : (tab._isHovered ? Theming.surfaceOn : Theming.surfaceVariantOn)
                    font.pixelSize: Theming.iconSizeMd

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }

            MatusText {
                text: tab.label
                color: tab.activeTab ? Theming.primaryContainerOn : (tab._isHovered ? Theming.surfaceOn : Theming.surfaceVariantOn)
                size: Theming.fontSizeNormal
                weight: tab.activeTab ? MatusText.Weight.DemiBold : MatusText.Weight.Medium

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            Rectangle {
                Layout.leftMargin: Math.round(2 * Theming.spacingMultiplier)
                implicitWidth: Math.round(20 * Theming.paddingMultiplier)
                implicitHeight: Math.round(20 * Theming.paddingMultiplier)
                radius: Theming.radiusSm
                color: tab.activeTab ? Theming.mix(Theming.primaryContainerOn, Theming.primaryContainer, 0.82) : Theming.surfaceContainerHighest

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusText {
                    anchors.centerIn: parent
                    text: tab.key
                    color: tab.activeTab ? Theming.primaryContainer : Theming.surfaceVariantOn
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.DemiBold
                }
            }
        }

        MouseArea {
            id: tabMa

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tab.activated()
        }
    }
}

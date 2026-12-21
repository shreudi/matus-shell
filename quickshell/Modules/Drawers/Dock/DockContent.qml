pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Modules.Bar

// Dock or taskbar app entry button.
Button {
    id: root

    enum IconStyle {
        Normal = 0,
        Tint = 1,
        Mono = 2
    }

    required property var appToplevel
    property real iconSize: Theming.dockIconSize
    property int orientation: BarGeometry.Orientation.Horizontal
    property bool edgeAtStart: MatusConfig.bar.position === "bottom"
    property real edgeOffset: Theming.dockConnectedYOffset
    property bool materialStyle: Theming.dockMaterial
    property int containerSize: Theming.dockContainerSize
    property int iconStyle: MatusConfig.dock.iconStyle
    property real iconTint: MatusConfig.dock.iconTint
    property real iconSaturation: MatusConfig.dock.iconSaturation
    property real iconContrast: MatusConfig.dock.iconContrast
    property real iconBrightness: MatusConfig.dock.iconBrightness
    property int separatorThickness: Theming.spacing
    readonly property bool appIsRunning: !_isSeparator && (appToplevel?.toplevelCount ?? 0) > 0

    property int _lastFocused: -1
    readonly property real _dotSize: Math.round(5 * Theming.paddingMultiplier)
    readonly property real _activeDotOpacity: 1.0
    readonly property real _inactiveDotOpacity: 0.4
    property int _rolledActiveShape: MaterialShape.Shape.Cookie9Sided
    property real _hop: 0
    property real _squash: 0
    readonly property bool _isVertical: root.orientation === BarGeometry.Orientation.Vertical
    readonly property real _edgeCenterOffsetX: root._isVertical ? ((root.edgeAtStart ? -1 : 1) * root.edgeOffset) : 0
    readonly property real _edgeCenterOffsetY: !root._isVertical ? ((root.edgeAtStart ? -1 : 1) * root.edgeOffset) : 0
    readonly property bool _isSeparator: appToplevel?.appId === "SEPARATOR"
    readonly property var _desktopEntry: {
        // Read entriesRevision so binding updates after DesktopEntries scans.
        const rev = MatusTaskbarService.entriesRevision
        if (_isSeparator || !appToplevel || !appToplevel.appId)
            return null
        return DesktopEntries.heuristicLookup(appToplevel.appId)
    }
    readonly property bool _appIsActive: !_isSeparator && (appToplevel?.toplevels?.some(t => t.activated === true) || false)
    readonly property bool _showIndicators: !_isSeparator && appIsRunning
    readonly property int _iconDisplaySize: root.materialStyle ? root._materialIconSize : Math.round(root.iconSize)
    readonly property bool _launching: !root._isSeparator && MatusTaskbarService.isLaunching(root.appToplevel ? root.appToplevel.appId : "")
    readonly property int _inactiveContainerSize: root.containerSize - Math.round(4 * Theming.paddingMultiplier)
    readonly property int _materialIconSize: Math.round(root.iconSize * 0.65)
    readonly property bool _stateActive: _appIsActive || btnHover.hovered
    readonly property bool _containerOpen: !_stateActive && appIsRunning
    readonly property bool _containerPinned: appToplevel?.pinned ?? false
    readonly property color _containerColor: _stateActive ? Theming.primaryContainer : Theming.withAlpha(_containerOpen ? (_containerPinned ? Theming.surfaceContainerHigh : Theming.surfaceContainerHighest) : Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    readonly property color _containerIconColor: _stateActive ? Theming.primaryContainerOn : (_containerOpen ? (_containerPinned ? Theming.surfaceOn : Theming.secondaryContainerOn) : Theming.surfaceVariantOn)
    readonly property var _activeShapePool: [MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Cookie7Sided, MaterialShape.Shape.Cookie9Sided, MaterialShape.Shape.Cookie12Sided, MaterialShape.Shape.Sunny, MaterialShape.Shape.Flower, MaterialShape.Shape.Clover8Leaf, MaterialShape.Shape.SoftBurst]
    readonly property int _containerShape: _appIsActive ? _rolledActiveShape : (appToplevel?.pinned ? MaterialShape.Shape.Circle : MaterialShape.Shape.Square)
    readonly property string _iconSource: {
        if (root._isSeparator)
            return ""

        const entryIcon = root._desktopEntry?.icon || ""
        const rawAppId = root.appToplevel?.appId || ""

        if (root.materialStyle) {
            let themed = MatusIconThemeService.resolve(entryIcon)
            if (themed === "" && rawAppId !== "")
                themed = MatusIconThemeService.resolve(rawAppId)
            if (themed !== "")
                return themed
        }

        if (entryIcon !== "") {
            const resolved = root._resolveThemedIcon(entryIcon)
            if (resolved !== "")
                return resolved
        }

        if (rawAppId !== "") {
            const resolved = root._resolveThemedIcon(rawAppId)
            if (resolved !== "")
                return resolved
        }

        const fallbackTarget = entryIcon || rawAppId
        if (fallbackTarget !== "")
            return Quickshell.iconPath(fallbackTarget, "application-x-executable")

        return ""
    }

    signal unpinRequested(string appId)
    signal previewHoverChanged(bool hovered)

    function _resolveThemedIcon(name) {
        if (!name)
            return ""

        if (name.startsWith("file://"))
            return name
        if (name.startsWith("/"))
            return "file://" + name

        const clean = name.replace(/\.(png|svg|xpm)$/i, "")

        let path = Quickshell.iconPath(clean, true)
        if (path !== "")
            return path

        const lower = clean.toLowerCase()
        if (lower !== clean) {
            path = Quickshell.iconPath(lower, true)
            if (path !== "")
                return path
        }

        if (clean.includes(".")) {
            const lastPart = clean.slice(clean.lastIndexOf(".") + 1).toLowerCase()
            if (lastPart !== "" && lastPart !== lower) {
                path = Quickshell.iconPath(lastPart, true)
                if (path !== "")
                    return path
            }
        }

        return ""
    }

    function _rollActiveShape() {
        _rolledActiveShape = _activeShapePool[Math.floor(Math.random() * _activeShapePool.length)]
    }

    on_AppIsActiveChanged: {
        if (_appIsActive)
            _rollActiveShape()
    }

    on_LaunchingChanged: {
        if (_launching) {
            bounceFinish.stop()
        } else if (_hop !== 0 || _squash !== 0) {
            launchBounce.stop()
            bounceFinish.restart()
        }
    }

    implicitWidth: root._isVertical ? (_isSeparator || !root.materialStyle ? root.iconSize + Theming.spacingMd : root.containerSize) : (_isSeparator ? root.separatorThickness : (root.materialStyle ? root.containerSize : root.iconSize + Theming.spacingMd))
    implicitHeight: root._isVertical ? (_isSeparator ? root.separatorThickness : (root.materialStyle ? root.containerSize : root.iconSize + Theming.spacingMd)) : (_isSeparator || !root.materialStyle ? root.iconSize + Theming.spacingMd : root.containerSize)
    padding: 0
    topInset: !root._isVertical ? (root.edgeAtStart ? -root.edgeOffset : root.edgeOffset) : 0
    bottomInset: !root._isVertical ? (root.edgeAtStart ? root.edgeOffset : -root.edgeOffset) : 0

    background: Rectangle {
        visible: !root.materialStyle
        radius: Theming.radiusSm
        color: {
            if (root.pressed)
                return Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
            if (btnHover.hovered && !root._isSeparator)
                return Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
            return "transparent"
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    contentItem: Item {
        id: container

        anchors.fill: parent

        // Divider
        Rectangle {
            visible: root._isSeparator
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenterOffset: root._edgeCenterOffsetX
            anchors.verticalCenterOffset: root._edgeCenterOffsetY
            width: root._isVertical ? root.iconSize * 0.6 : 2
            height: root._isVertical ? 2 : root.iconSize * 0.6
            color: Theming.withAlpha(Theming.surfaceOn, 0.15)
        }

        Item {
            id: iconHost

            visible: !root._isSeparator
            anchors.fill: parent
            scale: btnHover.hovered ? 1.10 : 1.0
            transformOrigin: root._isVertical ? (root.edgeAtStart ? Item.Left : Item.Right) : (root.edgeAtStart ? Item.Top : Item.Bottom)
            // Pin scale origin to the dock edge because transform lists ignore transformOrigin.
            transform: [
                Scale {
                    origin.x: root._isVertical ? (root.edgeAtStart ? 0 : iconHost.width) : (iconHost.width / 2)
                    origin.y: root._isVertical ? (iconHost.height / 2) : (root.edgeAtStart ? 0 : iconHost.height)
                    xScale: root._isVertical ? (1.0 - root._squash * 0.16) : (1.0 + root._squash * 0.16)
                    yScale: root._isVertical ? (1.0 + root._squash * 0.16) : (1.0 - root._squash * 0.16)
                },
                Translate {
                    x: root._isVertical ? root._hop : 0
                    y: root._isVertical ? 0 : root._hop
                }
            ]

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                }
            }

            // Material shape backing
            MaterialShape {
                visible: root.materialStyle && !root._isSeparator
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenterOffset: root._edgeCenterOffsetX
                anchors.verticalCenterOffset: root._edgeCenterOffsetY
                implicitSize: root._appIsActive ? root.containerSize : root._inactiveContainerSize
                shape: root._containerShape
                color: root._containerColor

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // App icon
            Image {
                id: appIcon

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenterOffset: root._edgeCenterOffsetX
                anchors.verticalCenterOffset: root._edgeCenterOffsetY
                width: root._iconDisplaySize
                height: root._iconDisplaySize
                source: root._iconSource
                sourceSize: Qt.size(root._iconDisplaySize * 2, root._iconDisplaySize * 2)
                fillMode: Image.PreserveAspectFit
                mipmap: true
                asynchronous: false
                layer.enabled: (root._iconSource !== "") && (root.iconStyle !== DockContent.IconStyle.Normal || root.materialStyle)
                layer.effect: MultiEffect {
                    colorization: root.materialStyle ? 1.0 : root.iconTint / 100
                    colorizationColor: root.materialStyle ? root._containerIconColor : Theming.primary
                    saturation: root.materialStyle ? -0.5 : root.iconSaturation / 100
                    contrast: root.materialStyle ? 0.0 : root.iconContrast / 100
                    brightness: root.materialStyle ? 0.0 : root.iconBrightness / 100
                }
            }

            // Running indicator dot
            Rectangle {
                visible: root._showIndicators && !root.materialStyle
                x: (parent.width - width) / 2 + root._edgeCenterOffsetX
                y: parent.height - height + root._edgeCenterOffsetY
                width: root._dotSize
                height: root._dotSize
                radius: height / 2
                color: root._appIsActive ? Theming.withAlpha(Theming.primary, root._activeDotOpacity) : Theming.withAlpha(Theming.surfaceOn, root._inactiveDotOpacity)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }

    onClicked: {
        if (_isSeparator || !appToplevel)
            return
        if (appToplevel.toplevelCount === 0) {
            MatusTaskbarService.launchApp(appToplevel.appId)
            return
        }

        _lastFocused = (_lastFocused + 1) % appToplevel.toplevelCount
        const toplevel = appToplevel.toplevels[_lastFocused]
        if (toplevel)
            toplevel.activate()
    }

    SequentialAnimation {
        id: launchBounce

        running: root._launching && root.visible
        loops: Animation.Infinite

        NumberAnimation {
            target: root
            property: "_hop"
            to: (root.edgeAtStart ? 1 : -1) * Math.round(root.iconSize * 0.38)
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveEmphasizedAccel
        }

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "_hop"
                to: 0
                duration: MatusMotion.durationMedium2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasizedDecel
            }
            NumberAnimation {
                target: root
                property: "_squash"
                to: 0.5
                duration: MatusMotion.durationMedium2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasizedDecel
            }
        }

        NumberAnimation {
            target: root
            property: "_squash"
            to: 0
            duration: MatusMotion.durationShort3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandard
        }
    }

    ParallelAnimation {
        id: bounceFinish

        NumberAnimation {
            target: root
            property: "_hop"
            to: 0
            duration: MatusMotion.durationFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }
        NumberAnimation {
            target: root
            property: "_squash"
            to: 0
            duration: MatusMotion.durationFastEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastEffects
        }
    }

    HoverHandler {
        id: btnHover

        onHoveredChanged: root.previewHoverChanged(btnHover.hovered)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton | Qt.RightButton

        onClicked: function (mouse) {
            if (root._isSeparator || !root.appToplevel)
                return
            if (mouse.button === Qt.MiddleButton) {
                MatusTaskbarService.launchApp(root.appToplevel.appId)
            } else if (mouse.button === Qt.RightButton) {
                if (root.appToplevel.pinned) {
                    root.unpinRequested(root.appToplevel.appId)
                } else {
                    MatusTaskbarService.togglePin(root.appToplevel.appId)
                }
            }
        }
    }
}

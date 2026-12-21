pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub

// illustrator for wallpaper parallax motion
MatusConnectedRect {
    id: root

    property var tone: null
    property int previewWorkspace: 2
    property bool pageShown: true
    property bool _userInteracting: false

    readonly property bool _isPageShown: pageShown && root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color accColor: effTone.acc
    readonly property color accOnColor: effTone.accOn
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on
    readonly property bool isVertical: MatusConfig.wallpaper.parallaxVertical

    implicitWidth: parent ? parent.width : 0
    implicitHeight: Math.round(200 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    // Auto-cycles workspace preview on repeat when parallax is enabled and page is shown (matching WallpaperParallaxState)
    Timer {
        id: parallaxCycleTimer

        interval: 2400
        running: root.enabled && root._isPageShown && MatusConfig.wallpaper.parallaxEnabled && !root._userInteracting
        repeat: true
        onTriggered: {
            root.previewWorkspace = (root.previewWorkspace % 4) + 1
        }
    }

    // Resumes auto-cycle 4s after user interaction
    Timer {
        id: resumeTimer

        interval: 4000
        repeat: false
        onTriggered: root._userInteracting = false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(12 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Viewport Stage — Miniature Desktop Display
        Rectangle {
            id: viewportFrame

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Math.round(14 * Theming.radiusMultiplier)
            color: "transparent"
            clip: true

            // Clipped wallpaper scene inside the viewport
            ClippingRectangle {
                id: clipViewport

                anchors.fill: parent
                anchors.margins: 2
                radius: Math.round(12 * Theming.radiusMultiplier)
                color: "transparent"

                // Overscaled Wallpaper Layer that shifts with workspace selection
                Item {
                    id: wallLayer

                    readonly property real overscan: Math.max(1.10, MatusConfig.wallpaper.parallaxZoom > 1.0 ? MatusConfig.wallpaper.parallaxZoom + 0.10 : 1.18)
                    readonly property real maxOffsetW: (width - clipViewport.width)
                    readonly property real maxOffsetH: (height - clipViewport.height)

                    width: Math.round(clipViewport.width * overscan)
                    height: Math.round(clipViewport.height * overscan)

                    x: {
                        if (root.isVertical)
                            return -Math.round(maxOffsetW * 0.5)
                        var frac = (root.previewWorkspace - 1) / 3.0
                        return -Math.round(maxOffsetW * frac)
                    }
                    y: {
                        if (!root.isVertical)
                            return -Math.round(maxOffsetH * 0.5)
                        var frac = (root.previewWorkspace - 1) / 3.0
                        return -Math.round(maxOffsetH * frac)
                    }

                    // Matching WallpaperContent.qml and WallpaperParallaxState motion curves
                    Behavior on x {
                        NumberAnimation {
                            duration: MatusMotion.durationLong4
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }
                    }

                    Behavior on y {
                        NumberAnimation {
                            duration: MatusMotion.durationLong4
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: MatusMotion.durationLong4
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }
                    }

                    Behavior on height {
                        NumberAnimation {
                            duration: MatusMotion.durationLong4
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }
                    }

                    // User's current wallpaper visual
                    MatusWallVisual {
                        anchors.fill: parent
                        poster: true
                        decodeSize: Qt.size(640, 360)
                        path: MatusConfig.wallpaper.enabled ? (MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()) : ""
                    }

                    // Fallback tonal gradient if wallpaper not yet loaded
                    Rectangle {
                        anchors.fill: parent
                        visible: !MatusConfig.wallpaper.enabled
                        color: root.effTone.bg
                    }

                    // Scrim for UI contrast
                    Rectangle {
                        anchors.fill: parent
                        color: Theming.scrim
                        opacity: 0.22
                    }
                }

                // Top Left: Parallax Depth Badge
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    height: Math.round(20 * Theming.paddingMultiplier)
                    width: depthRow.implicitWidth + Math.round(14 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: Theming.withAlpha(root.effTone.pill, 0.88)

                    RowLayout {
                        id: depthRow

                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusIcon {
                            text: "zoom_in"
                            font.pixelSize: Math.round(12 * Theming.paddingMultiplier)
                            color: root.accColor
                        }

                        MatusText {
                            text: Math.round((MatusConfig.wallpaper.parallaxZoom - 1.0) * 100) + "% depth"
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: root.effTone.pillOn
                        }
                    }
                }

                // Top Right: Motion Axis Badge
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                    height: Math.round(20 * Theming.paddingMultiplier)
                    width: axisRow.implicitWidth + Math.round(14 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: Theming.withAlpha(root.effTone.pill, 0.88)

                    RowLayout {
                        id: axisRow

                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusIcon {
                            text: root.isVertical ? "swap_vert" : "swap_horiz"
                            font.pixelSize: Math.round(12 * Theming.paddingMultiplier)
                            color: root.accColor
                        }

                        MatusText {
                            text: root.isVertical ? "Vertical" : "Horizontal"
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: root.effTone.pillOn
                        }
                    }
                }

                // Bottom Center: Interactive Workspace Pills
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: Math.round(8 * Theming.paddingMultiplier)
                    height: Math.round(26 * Theming.paddingMultiplier)
                    width: wsRow.implicitWidth + Math.round(14 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: Theming.withAlpha(root.effTone.pill, 0.88)

                    Row {
                        id: wsRow

                        anchors.centerIn: parent
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        Repeater {
                            model: 4

                            Rectangle {
                                id: wsPill

                                required property int index

                                readonly property int wsNum: index + 1
                                readonly property bool active: root.previewWorkspace === wsNum

                                width: active ? Math.round(24 * Theming.paddingMultiplier) : Math.round(16 * Theming.paddingMultiplier)
                                height: Math.round(16 * Theming.paddingMultiplier)
                                radius: height / 2
                                color: active ? root.accColor : Theming.withAlpha(root.effTone.on, 0.25)

                                Behavior on width {
                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }

                                MatusText {
                                    anchors.centerIn: parent
                                    text: wsPill.wsNum.toString()
                                    size: Theming.fontSizeSmallest
                                    weight: wsPill.active ? MatusText.Weight.DemiBold : MatusText.Weight.Regular
                                    color: wsPill.active ? root.accOnColor : root.effTone.pillOn
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root._userInteracting = true
                                        root.previewWorkspace = wsPill.wsNum
                                        resumeTimer.restart()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Direction Selector Bar (Horizontal vs Vertical)
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theming.spacingMultiplier)

            MatusButton {
                Layout.fillWidth: true
                size: MatusButton.Size.S
                textAlignment: Text.AlignHCenter
                iconName: "swap_horiz"
                text: "Horizontal Pan"
                tone: root.effTone
                active: !root.isVertical
                onClicked: {
                    root._userInteracting = true
                    MatusConfig.wallpaper.parallaxVertical = false
                    MatusLogger.log("Set", "Wallpaper parallax mode: Horizontal")
                    resumeTimer.restart()
                }
            }

            MatusButton {
                Layout.fillWidth: true
                size: MatusButton.Size.S
                textAlignment: Text.AlignHCenter
                iconName: "swap_vert"
                text: "Vertical Pan"
                tone: root.effTone
                active: root.isVertical
                onClicked: {
                    root._userInteracting = true
                    MatusConfig.wallpaper.parallaxVertical = true
                    MatusLogger.log("Set", "Wallpaper parallax mode: Vertical")
                    resumeTimer.restart()
                }
            }
        }
    }
}

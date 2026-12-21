pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

PanelWindow {
    id: root

    property var host: null

    readonly property var _monitor: Hyprland.monitorFor(root.screen)
    readonly property string _monitorName: root._monitor ? root._monitor.name : ""
    readonly property real _monitorScale: root._monitor ? root._monitor.scale : 1
    readonly property real _loupeSize: Math.round(152 * Theming.paddingMultiplier)
    readonly property real _zoomFactor: 10
    readonly property real _loupeHalf: root._loupeSize / 2
    readonly property real _edgeMargin: 16 * Theming.paddingMultiplier
    readonly property real _badgeTotalHeight: badge.implicitHeight + 10 * Theming.spacingMultiplier
    readonly property real _totalClusterHeight: root._loupeSize + root._badgeTotalHeight
    readonly property bool _flipBelow: (inputArea.mouseY - root._totalClusterHeight - root._edgeMargin) < 0
    readonly property real _clusterX: Math.max(root._edgeMargin, Math.min(root.width - root._loupeSize - root._edgeMargin, inputArea.mouseX - root._loupeHalf))
    readonly property real _clusterY: root._flipBelow ? Math.min(root.height - root._totalClusterHeight - root._edgeMargin, inputArea.mouseY + 28 * Theming.paddingMultiplier) : Math.max(root._edgeMargin, inputArea.mouseY - root._totalClusterHeight - 12 * Theming.paddingMultiplier)

    signal confirmed(var screenItem, string monitorName, int pixelX, int pixelY)
    signal cancelled

    visible: root.host !== null && root.host.isOpen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "matushell:colorpicker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.visible && !(root.host !== null && root.host.closing) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: root.host !== null && root.host.closing ? emptyRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onVisibleChanged: {
        if (root.visible) {
            fadeRoot.forceActiveFocus()
            if (freezeFrameItem.hasContent)
                screenTexSource.scheduleUpdate()
        }
    }

    Region {
        id: emptyRegion
    }

    // Fade wrapper
    Item {
        id: fadeRoot

        anchors.fill: parent
        focus: true
        opacity: (root.host !== null && root.host.isOpen && freezeFrameItem.hasContent && !root.host.closing) ? 1 : 0

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                root.cancelled()
                event.accepted = true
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
            captureSource: (root.host !== null && root.host.isOpen) ? root.screen : null
            live: false

            onHasContentChanged: {
                if (hasContent)
                    screenTexSource.scheduleUpdate()
            }
        }

        // Frozen frame texture for loupe shader
        ShaderEffectSource {
            id: screenTexSource

            sourceItem: freezeFrameItem
            recursive: false
            live: false
            smooth: false
        }

        // Dim scrim
        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(Theming.scrim, 0.3)
        }

        // Vertical crosshair line
        Rectangle {
            z: 9990
            visible: inputArea.containsMouse && (root.host === null || !root.host.closing)
            opacity: 0.3
            x: inputArea.mouseX
            y: 0
            width: 1
            height: root.height
            color: Theming.primary
        }

        // Horizontal crosshair line
        Rectangle {
            z: 9990
            visible: inputArea.containsMouse && (root.host === null || !root.host.closing)
            opacity: 0.3
            x: 0
            y: inputArea.mouseY
            width: root.width
            height: 1
            color: Theming.primary
        }

        // Magnifier loupe and info badge
        Item {
            id: loupeContainer

            z: 9995
            visible: inputArea.containsMouse && (root.host === null || !root.host.closing)
            width: root._loupeSize
            height: root._totalClusterHeight
            x: root._clusterX
            y: root._clusterY

            Item {
                id: loupeItem

                width: root._loupeSize
                height: root._loupeSize
                anchors.horizontalCenter: parent.horizontalCenter

                ShaderEffect {
                    id: loupeShader

                    property variant sourceTex: screenTexSource
                    property real loupeRadius: root._loupeHalf
                    property real zoomFactor: root._zoomFactor
                    property real ringWidth: 2 * Theming.paddingMultiplier
                    property vector2d screenResolution: Qt.vector2d(root.width, root.height)
                    property vector2d cursorPos: Qt.vector2d(inputArea.mouseX, inputArea.mouseY)
                    property color primaryColor: Theming.primary
                    property color reticleColor: Qt.rgba(1, 1, 1, 1)
                    property color outlineColor: Theming.outline

                    anchors.fill: parent
                    blending: true
                    fragmentShader: Qt.resolvedUrl("../../../Shaders/qsb/loupe.frag.qsb")

                    onStatusChanged: {
                        if (status === ShaderEffect.Error)
                            MatusLogger.error("Pick", "Loupe shader error: " + log)
                    }
                }
            }

            // Info pill
            Rectangle {
                id: badge

                anchors.top: loupeItem.bottom
                anchors.topMargin: 10 * Theming.spacingMultiplier
                anchors.horizontalCenter: loupeItem.horizontalCenter
                implicitWidth: badgeContent.implicitWidth + 24 * Theming.paddingMultiplier
                implicitHeight: Math.max(34 * Theming.paddingMultiplier, badgeContent.implicitHeight + 10 * Theming.paddingMultiplier)
                radius: Theming.radiusPill
                color: Theming.primaryContainer

                RowLayout {
                    id: badgeContent

                    anchors.centerIn: parent
                    spacing: 8 * Theming.spacingMultiplier

                    Rectangle {
                        implicitWidth: 22 * Theming.paddingMultiplier
                        implicitHeight: 22 * Theming.paddingMultiplier
                        radius: width / 2
                        color: Theming.primary

                        MatusIcon {
                            anchors.centerIn: parent
                            text: "colorize"
                            font.pixelSize: 13 * Theming.fontMultiplier
                            color: Theming.primaryOn
                        }
                    }

                    MatusText {
                        text: Math.round(inputArea.mouseX * root._monitorScale) + ", " + Math.round(inputArea.mouseY * root._monitorScale)
                        family: Theming.fontFamilyMono
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.DemiBold
                        color: Theming.primaryContainerOn
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 3
                        implicitHeight: 3
                        radius: 1.5
                        color: Theming.primaryContainerOn
                    }

                    MatusText {
                        text: "Click to copy"
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                        color: Theming.primaryContainerOn
                    }
                }
            }
        }

        // Fullscreen pointer input
        MouseArea {
            id: inputArea

            anchors.fill: parent
            hoverEnabled: true
            enabled: root.host !== null && !root.host.closing && freezeFrameItem.hasContent
            cursorShape: Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPressed: function (mouse) {
                if (mouse.button === Qt.RightButton) {
                    root.cancelled()
                    return
                }

                if (mouse.button === Qt.LeftButton) {
                    const scale = root._monitorScale
                    const pixelX = Math.max(0, Math.round(mouse.x * scale))
                    const pixelY = Math.max(0, Math.round(mouse.y * scale))
                    root.confirmed(root.screen, root._monitorName, pixelX, pixelY)
                }
            }
        }
    }
}

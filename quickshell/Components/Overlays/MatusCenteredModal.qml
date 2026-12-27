import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Components.Visual

Item {
    id: root

    property var bar: null
    property var targetScreen: null
    property bool isOpen: false
    property int modalWidth: 400
    property int modalHeight: 400
    property color surfaceColor: Theming.surface
    property string windowNamespace: ""
    default property alias contentData: contentSlot.data

    property string animationType: "scale"
    property int animationDuration: MatusMotion.durationFastSpatial
    property real animationScaleCollapsed: 0.94
    property real animationOffset: 12
    property var animationEnterCurve: MatusMotion.curveDefaultEffects
    property var animationExitCurve: MatusMotion.curveFastEffects

    property bool _animating: false
    property real _openProgress: isOpen ? 1 : 0

    readonly property real _animX: animationType === "slide" ? 15 * (1 - _openProgress) : 0
    readonly property real _animY: animationType === "slide" ? -30 * (1 - _openProgress) : animationOffset * (1 - _openProgress)
    readonly property real _scaleValue: animationScaleCollapsed + (1.0 - animationScaleCollapsed) * _openProgress
    readonly property real _opacityValue: isOpen ? 1 : Math.min(1, _openProgress)

    signal closeRequested
    signal closeFinished

    function open() {
        if (isOpen)
            return
        const screen = root.bar ? root.bar.screen : (root.targetScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null))
        if (!screen)
            return
        isOpen = true
        Qt.callLater(function () {
            panelWindow.screen = screen
            panelWindow.visible = true
            if (contentSlot.children.length > 0)
                contentSlot.children[0].forceActiveFocus()
            else
                animatedWrapper.forceActiveFocus()
        })
    }

    function close() {
        isOpen = false
    }

    function toggle() {
        isOpen ? close() : open()
    }

    onIsOpenChanged: {
        _animating = true
        _openProgress = isOpen ? 1 : 0
    }

    Behavior on _openProgress {
        NumberAnimation {
            duration: root.animationDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.isOpen ? root.animationEnterCurve : root.animationExitCurve
            onRunningChanged: {
                if (!running && root._animating) {
                    root._animating = false
                    if (!root.isOpen) {
                        panelWindow.visible = false
                        root.closeFinished()
                    }
                }
            }
        }
    }

    PanelWindow {
        id: panelWindow

        visible: false
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: root.windowNamespace
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: panelWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // Fullscreen dark scrim
        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(Theming.scrim, Theming.opacityScrim * root._openProgress)
            visible: root._openProgress > 0

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeRequested()
            }
        }

        Item {
            id: centeringContainer

            anchors.centerIn: parent
            width: root.modalWidth
            height: root.modalHeight

            Item {
                id: animatedWrapper

                anchors.fill: parent
                focus: true
                opacity: root._opacityValue
                scale: root._scaleValue
                x: root._animX
                y: root._animY
                transformOrigin: Item.Center

                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Escape) {
                        root.closeRequested()
                        event.accepted = true
                    }
                }

                // Consume clicks inside the card; hoverEnabled sinks hover under a stationary cursor (gotchas §14)
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: function (event) {
                        animatedWrapper.forceActiveFocus()
                        event.accepted = true
                    }
                }

                // Background + shadow (group-opacity FBO when translucent; bypassed in Liquid Glass mode)
                Item {
                    id: bgGroup

                    readonly property int _shadowMargin: Theming.shellShadowBlurMax

                    anchors.fill: parent
                    anchors.margins: -bgGroup._shadowMargin
                    opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
                    layer.enabled: root.visible && !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999

                    Rectangle {
                        id: bgRect

                        anchors.fill: parent
                        anchors.margins: bgGroup._shadowMargin
                        color: Theming.liquidGlassActive ? "transparent" : root.surfaceColor
                        radius: Theming.radiusLg

                        MatusShellShadow {}

                        MatusLiquidGlass {
                            anchors.fill: parent
                            visible: Theming.liquidGlassActive
                            radius: Theming.radiusLg
                            tint: root.surfaceColor
                            screenX: centeringContainer.x + animatedWrapper.x
                            screenY: centeringContainer.y + animatedWrapper.y
                        }
                    }
                }

                // Crisp border painted outside the group-opacity FBO
                Rectangle {
                    z: 1
                    anchors.fill: parent
                    visible: Theming.shellBorderEnabled && !Theming.liquidGlassActive
                    color: "transparent"
                    radius: Theming.radiusLg
                    border.width: Theming.shellBorderWidth
                    border.color: Theming.shellBorderColor
                }

                Item {
                    id: contentSlot

                    anchors.fill: parent
                }
            }
        }
    }
}

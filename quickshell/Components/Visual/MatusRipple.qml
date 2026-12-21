import QtQuick
import qs.Core

Item {
    id: root

    property color rippleColor: Theming.primary
    // Uniform radius fallback; per-corner radii override individually when set.
    property real cornerRadius: 0
    property real topLeftRadius: root.cornerRadius
    property real topRightRadius: root.cornerRadius
    property real bottomLeftRadius: root.cornerRadius
    property real bottomRightRadius: root.cornerRadius
    property bool rippleEnabled: true
    // True from press until fade completes, so hosts can gate layer.enabled on it.
    readonly property bool running: root._active
    property real _rippleMaxRadius: 0
    property bool _active: false
    // Guard against duplicate press events during Wayland focus transitions.
    property var _lastTriggerTime: 0

    function triggerRipple(px, py) {
        if (!root.rippleEnabled)
            return

        // Ignore duplicate triggers within 150ms.
        var now = Date.now()
        if (now - root._lastTriggerTime < 150)
            return
        root._lastTriggerTime = now

        const d = (ox, oy) => {
            return ox * ox + oy * oy
        }
        rippleFx.rippleCenterX = px
        rippleFx.rippleCenterY = py
        _rippleMaxRadius = Math.sqrt(Math.max(d(px, py), d(px, root.height - py), d(root.width - px, py), d(root.width - px, root.height - py)))
        rippleFadeAnim.stop()
        rippleFx.rippleRadius = 0
        rippleFx.rippleOpacity = Theming.opacityPress
        root._active = true
        rippleGrowAnim.restart()
        // Fallback release for callers that only handle onPressed.
        _autoFadeTimer.restart()
    }

    // Call from onReleased/onCanceled to fade while growth finishes.
    function fadeRipple() {
        _autoFadeTimer.stop()
        if (root._active)
            rippleFadeAnim.restart()
    }

    ShaderEffect {
        id: rippleFx

        property real rippleCenterX: 0
        property real rippleCenterY: 0
        property real rippleRadius: 0
        property real rippleOpacity: 0
        property real widthPx: root.width
        property real heightPx: root.height
        property real radiusTL: root.topLeftRadius
        property real radiusTR: root.topRightRadius
        property real radiusBL: root.bottomLeftRadius
        property real radiusBR: root.bottomRightRadius
        property real offsetX: 0
        property real offsetY: 0
        property real parentWidth: root.width
        property real parentHeight: root.height
        property vector4d rippleCol: Qt.vector4d(root.rippleColor.r, root.rippleColor.g, root.rippleColor.b, 1)

        anchors.fill: parent
        visible: root.rippleEnabled && root._active
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/ripple.frag.qsb")
    }

    Timer {
        id: _autoFadeTimer

        interval: MatusMotion.durationMedium2
        repeat: false
        onTriggered: root.fadeRipple()
    }

    NumberAnimation {
        id: rippleGrowAnim

        target: rippleFx
        property: "rippleRadius"
        from: 0
        to: root._rippleMaxRadius
        duration: MatusMotion.scaledMs(600)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveStandard
    }

    NumberAnimation {
        id: rippleFadeAnim

        target: rippleFx
        property: "rippleOpacity"
        to: 0
        duration: MatusMotion.scaledMs(1200)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultEffects
        onFinished: root._active = false
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core
import qs.Components.Animations

// Circular progress indicator supporting smooth arcs and wavy SDF rings
Item {
    id: root

    enum Type {
        Normal = 0,
        Wavy
    }

    property int type: MatusCircularProgress.Type.Normal
    property real value: 0
    property bool indeterminate: false
    property bool revealActive: true
    property int revealDelay: 0
    property real size: Theming.progressSize
    property real thickness: Theming.progressThickness
    property color indicatorColor: Theming.primary
    property color trackColor: Theming.surfaceContainerHighest
    property color stopColor: indicatorColor
    property bool showStopIndicator: true
    property string iconName: ""
    property color iconColor: indicatorColor
    property real gap: 4
    property real gapAngle: gap
    property real startAngle: -90
    property bool countdown: false
    property int animationType: MatusAnim.FastSpatial
    property int frequency: 8
    property real amplitudeMultiplier: 0.30
    readonly property real amplitude: Math.max(1.0, thickness * amplitudeMultiplier)
    property real phase: 0
    property bool animated: true
    readonly property real effectiveStartAngle: countdown ? (startAngle + (360 - _sweepAngle)) : startAngle
    property alias contentItem: centerLoader.sourceComponent

    readonly property real _radius: (type === MatusCircularProgress.Type.Wavy) ? (size - thickness) / 2 - amplitude : (size - thickness) / 2
    readonly property real _cx: size / 2
    readonly property real _cy: size / 2
    property bool _revealed: revealDelay === 0 && revealActive
    readonly property real _targetSweep: {
        if (indeterminate)
            return 120

        if (!_revealed)
            return 0

        return Math.max(0, Math.min(360, value * 360))
    }
    property real _sweepAngle: _targetSweep
    property real _currentPhase: phase + _waveProgress * 2 * Math.PI
    property real _waveProgress: 0

    function startReveal() {
        if (revealDelay > 0)
            revealTimer.restart()
        else
            _revealed = true
    }

    implicitWidth: size
    implicitHeight: size
    on_TargetSweepChanged: {
        if (!indeterminate)
            _sweepAngle = _targetSweep
    }
    onIndeterminateChanged: {
        if (indeterminate)
            _sweepAngle = 120
    }
    onRevealActiveChanged: {
        if (revealActive)
            startReveal()
        else {
            revealTimer.stop()
            _revealed = false
        }
    }

    // Kick reveal immediately if constructed while already open
    Component.onCompleted: {
        if (revealDelay > 0 && revealActive)
            startReveal()
    }

    // Normal mode: QtQuick.Shapes CurveRenderer
    Shape {
        id: progressShape

        visible: root.type === MatusCircularProgress.Type.Normal
        anchors.fill: parent
        asynchronous: true
        vendorExtensionsEnabled: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: activePath

            strokeColor: root._sweepAngle > (root.gapAngle * 2) ? root.indicatorColor : "transparent"
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: root._radius
                radiusY: root._radius
                startAngle: root.effectiveStartAngle + root.gapAngle
                sweepAngle: Math.max(0, root._sweepAngle - root.gapAngle * 2)
            }
        }

        ShapePath {
            id: trackPath

            strokeColor: (!root.indeterminate && (360 - root._sweepAngle) > (root.gapAngle * 2)) ? root.trackColor : "transparent"
            strokeWidth: root.thickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: root._radius
                radiusY: root._radius
                startAngle: (root.countdown ? root.startAngle : (root.startAngle + root._sweepAngle)) + root.gapAngle
                sweepAngle: Math.max(0, 360 - root._sweepAngle - root.gapAngle * 2)
            }
        }

        ShapePath {
            id: stopDot

            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: root.showStopIndicator && !root.indeterminate && root._sweepAngle > 0 && root._sweepAngle < 360 ? root.stopColor : "transparent"

            PathAngleArc {
                centerX: {
                    var angle = (root.startAngle - root.gapAngle) * Math.PI / 180
                    return root._cx + root._radius * Math.cos(angle)
                }
                centerY: {
                    var angle = (root.startAngle - root.gapAngle) * Math.PI / 180
                    return root._cy + root._radius * Math.sin(angle)
                }
                radiusX: root.thickness / 2
                radiusY: root.thickness / 2
                startAngle: 0
                sweepAngle: 360
            }
        }

        RotationAnimator on rotation {
            running: root.visible && root.revealActive && root.type === MatusCircularProgress.Type.Normal && root.indeterminate
            from: 0
            to: 360
            duration: MatusMotion.durationExtraLong2
            loops: Animation.Infinite
        }
    }

    // Wavy mode: GPU procedural fragment shader (SDF)
    ShaderEffect {
        id: wavyShader

        property real itemWidth: width
        property real itemHeight: height
        property real thickness: root.thickness
        property real radius: root._radius
        property real startAngle: (root.effectiveStartAngle * Math.PI) / 180
        property real sweepAngle: (root._sweepAngle * Math.PI) / 180
        property real gapAngle: (root.gapAngle * Math.PI) / 180
        property real amplitude: root.amplitude
        property real frequency: root.frequency
        property real phase: root._currentPhase
        property real showTrack: (!root.indeterminate && (360 - root._sweepAngle) > (root.gapAngle * 2)) ? 1.0 : 0.0
        property real showStop: root.showStopIndicator && !root.indeterminate ? 1.0 : 0.0
        property real pad0: 0.0
        property real pad1: 0.0
        property color indicatorColor: root.indicatorColor
        property color trackColor: root.trackColor
        property color stopColor: root.stopColor

        visible: root.type === MatusCircularProgress.Type.Wavy
        anchors.fill: parent
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/wavyprogress.frag.qsb")
    }

    MatusIcon {
        id: innerIcon

        visible: root.iconName !== "" && centerLoader.sourceComponent == null
        text: root.iconName
        fill: 1
        color: root.iconColor
        font.pixelSize: Math.round(root.size * 0.38)
        anchors.fill: parent
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Loader {
        id: centerLoader

        anchors.centerIn: parent
        active: sourceComponent != null
    }

    Behavior on _sweepAngle {
        enabled: !indeterminate

        MatusAnim {
            type: root.animationType
        }
    }

    Timer {
        id: revealTimer

        interval: MatusMotion.scaledMs(root.revealDelay)
        onTriggered: root._revealed = true
    }

    NumberAnimation on _waveProgress {
        running: root.visible && root.revealActive && (root.type === MatusCircularProgress.Type.Wavy ? root.animated : root.indeterminate)
        from: 0
        to: 1
        duration: MatusMotion.scaledMs(2500)
        easing.type: Easing.Linear
        loops: Animation.Infinite
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations

// M3 wave slider rendered via GPU fragment shader (waveslider.frag).
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property bool isPlaying: false
    property bool seekEnabled: true
    property bool revealActive: true
    property bool soundEnabled: true

    property int frequency: 7
    property real amplitudeMultiplier: 0.35

    property color trackColor: Theming.withAlpha(Theming.secondaryContainer, MatusConfig.appearance.layerTransparency)
    property color fillColor: Theming.primary
    property color playheadColor: Theming.primary
    property color stopColor: Theming.primary

    property real lineWidth: 16 * Theming.paddingMultiplier
    readonly property real amplitude: lineWidth * amplitudeMultiplier
    // Flatten amplitude to 0 when paused.
    property real currentAmp: isPlaying ? amplitude : 0
    // Active stroke renders thinner while waving.
    property real activeLineWidth: isPlaying ? lineWidth * 0.6 : lineWidth
    readonly property real wavelength: Math.max(1e-6, root._effectiveWidth / Math.max(1, root.frequency))

    readonly property real _handleWidth: 4 * Theming.paddingMultiplier
    readonly property real _handleBaseHeight: 44 * Theming.paddingMultiplier
    readonly property real _handleHoverHeight: 48 * Theming.paddingMultiplier
    readonly property real _handlePressHeight: 52 * Theming.paddingMultiplier
    readonly property real _handleGap: 6 * Theming.spacingMultiplier
    readonly property real _trackHeight: 16 * Theming.paddingMultiplier
    readonly property real _trackOuterRadius: 8 * Theming.paddingMultiplier
    readonly property real _trackInnerRadius: 2 * Theming.paddingMultiplier

    property bool _dragging: false
    property real _dragPos: 0
    property real _waveProgress: 0

    // Skipped when isPlaying on show to avoid compounding with wave repaint.
    property real _revealFactor: 0
    property bool _revealComplete: false

    readonly property real _range: to - from
    readonly property real _normalizedValue: (value - from) / Math.max(1e-6, _range)
    property real _pos: _dragging ? _dragPos : Math.max(0, Math.min(1, _normalizedValue * _revealFactor))
    readonly property real _phase: _waveProgress * 2 * Math.PI
    readonly property real _effectiveWidth: Math.max(1e-6, root.width - root._handleWidth - root._handleGap * 2)
    readonly property real _filledWidth: Math.max(0, Math.min(root._effectiveWidth, root._pos * root._effectiveWidth))
    readonly property real _handleX: root._filledWidth + root._handleGap
    readonly property real _k: (2 * Math.PI) / Math.max(1e-6, wavelength)
    readonly property real _capX: root._filledWidth <= 0 ? 0 : Math.min(root._trackOuterRadius, root._filledWidth)
    readonly property real _flatness: 1 - Math.min(1, Math.max(0, root.currentAmp / Math.max(1e-6, root.amplitude)))
    readonly property real _tcR: root._trackInnerRadius + (root.activeLineWidth / 2 - root._trackInnerRadius) * (1 - root._flatness)
    readonly property real _endX: Math.max(root._capX, root._filledWidth - root._tcR)

    signal seekRequested(real position)

    // Runs on Completed too because warm loaders can miss onRevealActiveChanged.
    function startReveal() {
        if (root.isPlaying) {
            root._revealFactor = 1
            root._revealComplete = true
        } else {
            root._revealFactor = 0
            _revealAnimation.start()
        }
    }

    onRevealActiveChanged: {
        if (!root.revealActive) {
            if (_revealAnimation.running)
                _revealAnimation.stop()
            root._revealComplete = false
            root._revealFactor = 0
            return
        }
        startReveal()
    }

    Component.onCompleted: {
        if (revealActive)
            startReveal()
    }

    implicitHeight: Math.max(amplitude * 2 + lineWidth, _handleBaseHeight)

    Behavior on currentAmp {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.OutCubic
        }
    }

    Behavior on activeLineWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.OutCubic
        }
    }

    Behavior on _pos {
        // Disabled during reveal so _pos tracks _revealFactor directly.
        enabled: !root._dragging && root._revealComplete

        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Uses NumberAnimation instead of Behavior for onRunningChanged.
    NumberAnimation {
        id: _revealAnimation

        target: root
        property: "_revealFactor"
        from: 0
        to: 1
        duration: MatusMotion.durationDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial

        onRunningChanged: if (!running)
            root._revealComplete = true
    }

    // Inactive track
    Rectangle {
        id: remaining

        x: root._handleX + root._handleWidth + root._handleGap
        width: Math.max(0, root.width - x)
        height: root._trackHeight

        radius: root._trackOuterRadius
        topLeftRadius: root._trackInnerRadius
        bottomLeftRadius: root._trackInnerRadius
        topRightRadius: root._trackOuterRadius
        bottomRightRadius: root._trackOuterRadius

        color: root.trackColor
        visible: width > 0
        anchors.verticalCenter: parent.verticalCenter

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        // Stop dot
        Rectangle {
            width: 4 * Theming.paddingMultiplier
            height: 4 * Theming.paddingMultiplier
            radius: width / 2
            color: root.stopColor
            anchors.right: parent.right
            anchors.rightMargin: 6 * Theming.paddingMultiplier
            anchors.verticalCenter: parent.verticalCenter
            visible: parent.width > 12 * Theming.paddingMultiplier && root.seekEnabled
        }
    }

    // Active wave track
    ShaderEffect {
        id: waveShader

        property real itemWidth: width
        property real itemHeight: height
        property real capX: root._capX
        property real endX: root._endX
        property real filledWidth: root._filledWidth
        property real lineWidth: root.activeLineWidth
        property real amplitude: root.currentAmp
        property real k: root._k
        property real phase: root._phase
        property real tcR: root._tcR
        property color fillColor: root.fillColor

        anchors.fill: parent
        z: 1
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/waveslider.frag.qsb")
    }

    // Handle
    Rectangle {
        id: handle

        visible: root.seekEnabled
        width: root._handleWidth
        height: {
            if (mouseArea.pressed)
                return root._handlePressHeight
            if (mouseArea.containsMouse)
                return root._handleHoverHeight
            return root._handleBaseHeight
        }
        radius: 2 * Theming.paddingMultiplier
        color: root.playheadColor
        x: root._handleX
        z: 3
        anchors.verticalCenter: parent.verticalCenter

        Behavior on height {
            NumberAnimation {
                duration: MatusMotion.durationFastSpatial
                easing.type: Easing.OutBack
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: MatusMotion.durationDefaultEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultEffects
            }
        }
    }

    // Phase animation
    NumberAnimation on _waveProgress {
        running: root.revealActive && root.isPlaying
        from: 0
        to: 1
        duration: 2000
        easing.type: Easing.Linear
        loops: Animation.Infinite
    }

    // Seek interaction
    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.seekEnabled
        preventStealing: true
        cursorShape: root.seekEnabled ? (pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor) : Qt.ArrowCursor

        onPressed: function (mouse) {
            root._dragging = true
            root._dragPos = Math.max(0, Math.min(1, mouse.x / root.width))
        }

        onPositionChanged: function (mouse) {
            if (root._dragging)
                root._dragPos = Math.max(0, Math.min(1, mouse.x / root.width))
        }

        onReleased: function (mouse) {
            if (root._dragging) {
                root._dragPos = Math.max(0, Math.min(1, mouse.x / root.width))
                if (root.soundEnabled)
                    MatusSoundService.playUi("ui-tick")
                root.seekRequested(root.from + root._dragPos * root._range)
                root._dragging = false
            }
        }

        onCanceled: root._dragging = false
    }
}

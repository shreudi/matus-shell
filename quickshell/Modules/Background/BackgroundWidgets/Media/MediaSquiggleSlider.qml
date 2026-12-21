pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations

// Squiggle seek slider shared by media widget variants
Item {
    id: root

    property real position: 0
    property real duration: 0
    property bool canSeek: false
    property bool isPlaying: false
    property color waveColor: Theming.withAlpha(Theming.surfaceOn, 0.4)
    property color trackColor: Theming.withAlpha(Theming.surfaceOn, 0.95)
    property color thumbColor: Theming.surfaceOn
    property real lineWidth: 2.5
    property real waveAmplitude: 3.25
    property real waveLength: 20
    property real thumbSize: 13
    // Canvas backing-store scale (widget renderScale) so the stroke stays
    // crisp when the widget canvas is scaled up.
    property real pixelScale: 1

    property bool _dragging: false
    property real _dragRatio: 0
    property real _waveProgress: 0
    // Flatten-on-pause, mirroring MatusWaveSlider: amplitude eases to 0
    // when playback stops so the played portion settles into the track.
    property real _amp: root.isPlaying ? root.waveAmplitude : 0

    readonly property real _ratio: root._dragging ? root._dragRatio : (root.duration > 0 ? Math.max(0, Math.min(1, root.position / root.duration)) : 0)
    readonly property real _thumbX: Math.max(root.thumbSize / 2, Math.min(root.width - root.thumbSize / 2, root._ratio * root.width))
    readonly property real _k: 2 * Math.PI / Math.max(1, root.waveLength)
    readonly property real _phase: -root._waveProgress * 2 * Math.PI
    readonly property real _capX: Math.min(root.lineWidth / 2, root._thumbX)
    readonly property real _endX: Math.max(root._capX, root._thumbX)

    signal seekRequested(real position)

    implicitWidth: 100
    implicitHeight: 18

    Behavior on _amp {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    // Traveling wave while playing, same 2s loop as MatusWaveSlider.
    NumberAnimation on _waveProgress {
        running: root.isPlaying && root.visible
        from: 0
        to: 1
        duration: MatusMotion.scaledMs(2000)
        easing.type: Easing.Linear
        loops: Animation.Infinite
    }

    // Remaining straight track
    Rectangle {
        x: root._thumbX
        width: Math.max(0, root.width - x)
        height: root.lineWidth
        radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        color: root.trackColor
        visible: width > 0
    }

    // Played squiggle rendered via GPU SDF shader (no CPU 2D Canvas)
    ShaderEffect {
        property real itemWidth: width
        property real itemHeight: height
        property real capX: root._capX
        property real endX: root._endX
        property real filledWidth: root._thumbX
        property real lineWidth: root.lineWidth
        property real amplitude: root._amp
        property real k: root._k
        property real phase: root._phase
        property real tcR: root.lineWidth / 2
        property color fillColor: root.waveColor

        anchors.fill: parent
        z: 1
        blending: true
        fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/waveslider.frag.qsb")
    }

    // Thumb
    Rectangle {
        x: root._thumbX - width / 2
        width: root.thumbSize
        height: root.thumbSize
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        color: root.thumbColor
        z: 2
    }

    MouseArea {
        id: seekArea

        function ratioAt(mouseX) {
            return Math.max(0, Math.min(1, mouseX / Math.max(1, root.width)))
        }

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        enabled: root.canSeek && root.duration > 0
        cursorShape: enabled ? (pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor) : Qt.ArrowCursor

        onPressed: mouse => {
            root._dragging = true
            root._dragRatio = ratioAt(mouse.x)
        }

        onPositionChanged: mouse => {
            if (root._dragging)
                root._dragRatio = ratioAt(mouse.x)
        }

        onReleased: mouse => {
            if (root._dragging) {
                root.seekRequested(ratioAt(mouse.x) * root.duration)
                root._dragging = false
            }
        }

        onCanceled: root._dragging = false
    }
}

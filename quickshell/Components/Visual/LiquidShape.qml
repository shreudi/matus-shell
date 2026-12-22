pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes

// Animated liquid level inside an M3 expressive shape with a dual-tone glyph
Item {
    id: root

    property real implicitSize: Math.round(48 * Theming.paddingMultiplier)
    property real fillLevel: 0
    property int shape: MaterialShape.Shape.Gem
    property string iconName: ""
    property color accent: Theming.primary
    property color accentOn: Theming.primaryOn
    property color waveColor: accent
    property color backdropColor: Theming.withAlpha(accent, 0.15)
    property bool active: false
    property real waves: 1.0
    property real customAmplitude: -1
    property real customPhase: -1
    default property alias content: customContent.data

    property real _phase: 0
    property real _splashAmplitude: 0
    readonly property real _clampedFill: Math.max(0, Math.min(1, root.fillLevel))
    readonly property real _baseAmplitude: Theming.paddingMultiplier
    readonly property real _currentAmplitude: root.customAmplitude >= 0 ? root.customAmplitude : (_baseAmplitude + _splashAmplitude)
    readonly property real _effectivePhase: root.customPhase >= 0 ? root.customPhase : root._phase

    function pointAtAngle(angleDegrees: real): point {
        return shapeMask.pointAtAngle(angleDegrees)
    }

    width: implicitSize
    height: implicitSize

    onShapeChanged: if (visible)
        maskSource.scheduleUpdate()
    onImplicitSizeChanged: if (visible)
        maskSource.scheduleUpdate()
    onVisibleChanged: if (visible)
        maskSource.scheduleUpdate()

    onActiveChanged: if (active)
        splashAnim.restart()

    Component.onCompleted: if (visible)
        maskSource.scheduleUpdate()

    FrameAnimation {
        running: root.active && root.visible && root.customPhase < 0
        onTriggered: root._phase += 0.05 * frameTime * 60
    }

    NumberAnimation {
        id: splashAnim

        target: root
        property: "_splashAmplitude"
        from: 8 * Theming.paddingMultiplier
        to: 0
        duration: MatusMotion.scaledMs(1500)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveStandardDecel
    }

    // Offscreen shape silhouette mask
    MaterialShape {
        id: shapeMask

        visible: false
        layer.enabled: root.visible
        layer.smooth: true
        shape: root.shape
        implicitSize: root.implicitSize
    }

    // Static silhouette grab; only re-grabbed on shape/size change
    ShaderEffectSource {
        id: maskSource

        sourceItem: shapeMask
        smooth: true
        live: false
    }

    // Single GPU pass: shape mask × (backdrop + wave fill)
    ShaderEffect {
        property variant maskTex: maskSource
        property real itemWidth: width
        property real itemHeight: height
        property real fill: root._clampedFill
        property real phase: root._effectivePhase
        property real amplitude: root._currentAmplitude
        property real waves: root.waves
        property color colorWave: root.waveColor
        property color colorBackdrop: root.backdropColor

        anchors.fill: parent
        blending: true
        fragmentShader: Qt.resolvedUrl("../../Shaders/qsb/liquidshape.frag.qsb")

        onStatusChanged: {
            if (status === ShaderEffect.Error)
                MatusLogger.error("Liq", "LiquidShape shader error: " + log)
        }
    }

    // Dual-tone glyph split at the mean liquid level (hidden when custom content is supplied)
    Item {
        id: glyph

        visible: root.iconName !== "" && customContent.children.length === 0
        anchors.fill: parent

        MatusIcon {
            anchors.fill: parent
            text: root.iconName
            fill: 1
            color: root.accent
            font.pixelSize: Math.round(Math.min(root.width, root.height) * 0.42)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Submerged copy clipped at the liquid surface
        Item {
            id: liquidClip

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            height: glyph.height * root._clampedFill

            MatusIcon {
                y: liquidClip.height - glyph.height
                width: glyph.width
                height: glyph.height
                text: root.iconName
                fill: 1
                color: root.accentOn
                font.pixelSize: Math.round(Math.min(root.width, root.height) * 0.42)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }

    // Optional custom overlay slot
    Item {
        id: customContent

        anchors.fill: parent
    }
}

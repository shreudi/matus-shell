pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Shared vinyl disc and spoke-halo visualiser (cava retention owned by host)
Item {
    id: root

    property bool isOpen: false
    property var player: null
    property int discSize: Math.round(126 * Theming.paddingMultiplier)
    property int ringGap: Math.round(2 * Theming.paddingMultiplier)
    property int hubSize: Math.round(48 * Theming.paddingMultiplier)
    property int hubToothWidth: Math.max(2, Math.round(4 * Theming.paddingMultiplier))
    property int axleSize: Math.round(10 * Theming.paddingMultiplier)
    property int artSourceSize: 256
    property int haloDelayBase: 300
    property int reelDelayBase: 200
    property int fallbackIconSize: Theming.iconSizeLg
    readonly property bool hasArt: root.player ? root.player.trackArtUrl.length > 0 : false
    readonly property bool isPlaying: root.player ? root.player.isPlaying : false
    readonly property int centerSurfaceSize: Math.round(root.discSize * 0.35)
    readonly property real rootRadius: root.discSize / 2 + root.ringGap
    readonly property real maxMagnitude: Math.max(0, Math.min(width, height) / 2 - root.rootRadius - Math.round(4 * Theming.paddingMultiplier))
    readonly property int spokeCount: 56
    readonly property int binCount: root.spokeCount / 2
    readonly property int barWidth: Math.max(2, Math.round(3 * Theming.paddingMultiplier))
    readonly property int stubLength: Math.max(2, Math.round(3 * Theming.paddingMultiplier))

    property var _bins: new Array(28)

    function _updateHaloBins() {
        const src = root.isOpen ? MatusCavaService.cavaData : []
        const n = src.length
        const out = root._bins
        if (n === 0) {
            for (let i = 0; i < 28; i++)
                out[i] = 0
        } else {
            for (let i = 0; i < root.binCount; i++) {
                const start = Math.floor(i * n / root.binCount)
                const end = Math.min(n, Math.max(start + 1, Math.floor((i + 1) * n / root.binCount)))
                let sum = 0
                for (let j = start; j < end; j++)
                    sum += src[j]
                out[i] = Math.max(0, Math.min(1, sum / (end - start)))
            }
        }
        haloShader.b0 = Qt.vector4d(out[0], out[1], out[2], out[3])
        haloShader.b1 = Qt.vector4d(out[4], out[5], out[6], out[7])
        haloShader.b2 = Qt.vector4d(out[8], out[9], out[10], out[11])
        haloShader.b3 = Qt.vector4d(out[12], out[13], out[14], out[15])
        haloShader.b4 = Qt.vector4d(out[16], out[17], out[18], out[19])
        haloShader.b5 = Qt.vector4d(out[20], out[21], out[22], out[23])
        haloShader.b6 = Qt.vector4d(out[24], out[25], out[26], out[27])
    }

    function resetEntrance() {
        reelAnim.reset()
        haloAnim.reset()
    }

    function startEntrance() {
        reelAnim.start()
        haloAnim.start()
    }

    onIsOpenChanged: {
        if (isOpen) {
            root._updateHaloBins()
            resetEntrance()
            Qt.callLater(startEntrance)
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            root._updateHaloBins()
            Qt.callLater(startEntrance)
        }
    }

    Connections {
        function onCavaDataChanged() {
            if (root.isOpen)
                root._updateHaloBins()
        }

        target: MatusCavaService
    }

    // Spoke Halo
    Item {
        id: halo

        anchors.fill: parent

        FadeAnim {
            id: haloAnim

            target: halo
            delayBase: root.haloDelayBase
        }

        ShaderEffect {
            id: haloShader

            property real itemWidth: width
            property real itemHeight: height
            property real innerRadius: root.rootRadius
            property real barWidth: root.barWidth
            property real stubLength: root.stubLength
            property real maxMagnitude: root.maxMagnitude
            property int spokeCount: root.spokeCount
            property int binCount: root.binCount
            property color spokeColor: Theming.primary
            // 7 vec4 uniforms carrying 4 cava bins each (28 bins max).
            property vector4d b0: Qt.vector4d(0, 0, 0, 0)
            property vector4d b1: Qt.vector4d(0, 0, 0, 0)
            property vector4d b2: Qt.vector4d(0, 0, 0, 0)
            property vector4d b3: Qt.vector4d(0, 0, 0, 0)
            property vector4d b4: Qt.vector4d(0, 0, 0, 0)
            property vector4d b5: Qt.vector4d(0, 0, 0, 0)
            property vector4d b6: Qt.vector4d(0, 0, 0, 0)

            anchors.fill: parent
            blending: true
            fragmentShader: Qt.resolvedUrl("../../../../../Shaders/qsb/spokehalo.frag.qsb")

            onStatusChanged: {
                if (status === ShaderEffect.Error)
                    MatusLogger.error("Dash", "Halo shader error: " + log)
            }
        }
    }

    // Rotating Vinyl Disc
    Item {
        id: rotator

        anchors.centerIn: parent
        width: root.discSize
        height: root.discSize

        PopAnim {
            id: reelAnim

            target: rotator
            delayBase: root.reelDelayBase
        }

        RotationAnimation on rotation {
            running: true
            paused: !(root.isOpen && root.isPlaying)
            from: 0
            to: 360
            duration: MatusMotion.scaledMs(24000)
            loops: Animation.Infinite
        }

        // Base disc for fallback color
        MaterialShape {
            id: baseDisc

            anchors.fill: parent
            shape: MaterialShape.Shape.Circle
            color: Theming.secondaryContainer
        }

        // Full-disc cover art, circularly masked in a single shader pass
        Image {
            id: artImage

            anchors.fill: parent
            visible: false
            source: root.player ? root.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            retainWhileLoading: true
            smooth: true
            sourceSize.height: root.artSourceSize
        }

        // Static grab; re-grabbed whenever the art (re)loads or when reopened after a track change
        ShaderEffectSource {
            id: artTexSource

            sourceItem: artImage
            smooth: true
            live: false
        }

        Connections {
            function onStatusChanged() {
                if (artImage.status === Image.Ready)
                    artTexSource.scheduleUpdate()
            }

            target: artImage
        }

        Connections {
            function onIsOpenChanged() {
                if (root.isOpen && artImage.status === Image.Ready)
                    artTexSource.scheduleUpdate()
            }

            target: root
        }

        ShaderEffect {
            property variant artTex: artTexSource
            property real itemWidth: width
            property real itemHeight: height

            anchors.fill: parent
            visible: root.hasArt
            blending: true
            fragmentShader: Qt.resolvedUrl("../../../../../Shaders/qsb/discart.frag.qsb")

            onStatusChanged: {
                if (status === ShaderEffect.Error)
                    MatusLogger.error("Dash", "Disc art shader error: " + log)
            }
        }

        // Dark center surface
        Rectangle {
            anchors.centerIn: parent
            width: root.centerSurfaceSize
            height: width
            radius: width / 2
            color: Theming.shadow
            antialiasing: true
        }

        // Toothed center gear hub
        MaterialShape {
            anchors.centerIn: parent
            implicitSize: root.hubSize
            shape: MaterialShape.Shape.Cookie6Sided
            color: "transparent"
            strokeColor: Theming.primaryFixed // always bright
            strokeWidth: root.hubToothWidth
        }

        // Axle cap at exact center
        Rectangle {
            anchors.centerIn: parent
            visible: root.hasArt
            width: root.axleSize
            height: width
            radius: width / 2
            color: "white" // always white cause Dark center is shadow/always black
        }
    }

    // Fallback icon
    MatusIcon {
        anchors.centerIn: parent
        visible: !root.hasArt
        text: "music_off"
        color: "white" // always white cause Dark center is shadow/always black
        font.pixelSize: root.fallbackIconSize
        opacity: Theming.opacityNearFull
    }
}

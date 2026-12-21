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
            dataCanvas.requestPaint()
            resetEntrance()
            Qt.callLater(startEntrance)
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            dataCanvas.requestPaint()
            Qt.callLater(startEntrance)
        }
    }

    Connections {
        function onCavaDataChanged() {
            if (root.isOpen)
                dataCanvas.requestPaint()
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

        Canvas {
            id: dataCanvas

            // Pre-allocated grey table avoids color allocations in onPaint
            readonly property var greys: {
                const g = new Array(256)
                for (let i = 0; i < 256; i++) {
                    const f = i / 255
                    g[i] = Qt.rgba(f, f, f, 1)
                }
                return g
            }

            width: root.binCount
            height: 1
            visible: false
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Cooperative

            onPaint: {
                const ctx = getContext("2d")
                const g = dataCanvas.greys
                const src = root.isOpen ? MatusCavaService.cavaData : []
                const n = src.length
                if (n === 0) {
                    ctx.fillStyle = g[0]
                    ctx.fillRect(0, 0, width, 1)
                } else {
                    // Downsample cava bins into the halo's mirror-mapped bins
                    for (let i = 0; i < root.binCount; i++) {
                        const start = Math.floor(i * n / root.binCount)
                        const end = Math.min(n, Math.max(start + 1, Math.floor((i + 1) * n / root.binCount)))
                        let sum = 0
                        for (let j = start; j < end; j++)
                            sum += src[j]
                        const level = Math.max(0, Math.min(1, sum / (end - start)))
                        ctx.fillStyle = g[(level * 255) | 0]
                        ctx.fillRect(i, 0, 1, 1)
                    }
                }
                dataTexSource.scheduleUpdate()
            }

            Component.onCompleted: requestPaint()
        }

        ShaderEffectSource {
            id: dataTexSource

            sourceItem: dataCanvas
            hideSource: true
            smooth: false
            live: false
        }

        ShaderEffect {
            property variant dataTex: dataTexSource
            property real itemWidth: width
            property real itemHeight: height
            property real innerRadius: root.rootRadius
            property real barWidth: root.barWidth
            property real stubLength: root.stubLength
            property real maxMagnitude: root.maxMagnitude
            property int spokeCount: root.spokeCount
            property int binCount: root.binCount
            property color spokeColor: Theming.primary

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
            smooth: true
            sourceSize.height: root.artSourceSize
        }

        // Static grab; re-grabbed whenever the art (re)loads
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

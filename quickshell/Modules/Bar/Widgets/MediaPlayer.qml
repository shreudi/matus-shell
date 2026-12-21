pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    readonly property var player: MatusMprisService.activePlayer
    readonly property bool hasPlayer: root.player !== null
    readonly property bool hasTrack: root.hasPlayer && (root.player.trackTitle || root.player.trackArtist)
    readonly property bool isPlaying: root.hasPlayer && root.player.isPlaying
    readonly property string ringStyle: MatusConfig.bar.widgets.mediaPlayer?.style ?? "outline"
    readonly property real progress: {
        if (!root.hasPlayer || !root.isPlaying && !root.hasTrack)
            return 0
        const len = (root.player.lengthSupported && root.player.length > 0) ? root.player.length : MatusMprisService.activePlayerStableLength
        if (len > 0 && root.player.positionSupported)
            return Math.max(0, Math.min(1, root.player.position / len))
        return root.isPlaying ? 1.0 : 0
    }
    readonly property real degree: Math.max(0, Math.min(360, root.progress * 360))
    property real sweep: 0
    property bool hoverActive: false

    readonly property string iconName: root.isPlaying ? "music_note" : (root.hasTrack ? "play_arrow" : "music_off")
    readonly property color accent: root.hasTrack || root.isPlaying ? Theming.primary : Theming.withAlpha(Theming.primary, 0.4)
    readonly property color iconColor: root.hasTrack || root.isPlaying ? root.groupOnColor : Theming.withAlpha(root.groupOnColor, Theming.opacityHint)

    // Proportional to pill height so the cookie never clips inside MatusBarPillWidget
    readonly property real materialArtSize: Theming.barPillHeight - Math.round(8 * Theming.paddingMultiplier)
    readonly property real materialCapsuleHeight: Math.round(Theming.barPillHeight * 0.68)
    readonly property real materialCookieSize: Theming.barPillHeight - Math.round(6 * Theming.paddingMultiplier)
    readonly property real materialEndCap: Math.round(22 * Theming.paddingMultiplier)

    // Reset to zero with Behavior disabled, then animate to target degree
    function replayReveal() {
        sweepBehavior.enabled = false
        sweep = 0
        sweepBehavior.enabled = true
        sweep = degree
    }

    // Breathing room & interaction
    padLeft: Math.round(4 * Theming.paddingMultiplier)
    padRight: Math.round((root.ringStyle === "material" && root.hasPlayer ? 4 : 10) * Theming.paddingMultiplier)
    padTop: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(4 * Theming.paddingMultiplier) : root.padH
    padBottom: root.orientation === BarGeometry.Orientation.Vertical ? Math.round(4 * Theming.paddingMultiplier) : root.padH
    spacing: Theming.spacingSm
    onClicked: {
        if (MatusConfig.bar.widgets.mediaPlayer.clickAction === "dashboard")
            MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["music", root])
        else
            MatusOverlays.requestOverlay("mediaPlayer", "toggleWithAnchor", [root])
    }
    onDegreeChanged: sweep = degree

    Component.onCompleted: replayReveal()

    Connections {
        function onHoveredChanged() {
            if (root.hovered) {
                replayTimer.restart()
            } else {
                replayTimer.stop()
                root.hoverActive = false
            }
        }

        target: root
    }

    Timer {
        id: replayTimer

        interval: 0
        onTriggered: {
            root.hoverActive = true
            root.replayReveal()
        }
    }

    Behavior on sweep {
        id: sweepBehavior

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Loader {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        sourceComponent: root.ringStyle === "material" ? (root.orientation === BarGeometry.Orientation.Vertical ? vinylComp : materialComp) : (root.ringStyle === "filled" ? filledComp : outlineComp)
    }

    // Plain Text avoids capturing hover events from the pill
    MatusText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        verticalAlignment: Text.AlignVCenter
        size: Theming.fontSizeSmall
        color: Theming.withAlpha(root.groupOnColor, Theming.opacityHint)
        text: "No media playing"
        visible: root.orientation !== BarGeometry.Orientation.Vertical && !root.hasTrack && root.ringStyle !== "material"
    }

    // Single-line title/artist only for the ring modes — the material mode
    // stacks them inside MaterialMedia instead.
    MatusSwapText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.maximumWidth: Math.round(110 * Theming.paddingMultiplier)
        size: Theming.fontSizeSmall
        weight: MatusText.Weight.Medium
        color: root.groupOnColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.hasTrack ? (root.player.trackTitle || "") : ""
        visible: root.orientation !== BarGeometry.Orientation.Vertical && root.hasTrack && root.player.trackTitle && root.ringStyle !== "material"
    }

    MatusText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        verticalAlignment: Text.AlignVCenter
        size: Theming.fontSizeSmall
        color: root.groupOnColor
        text: "•"
        visible: root.orientation !== BarGeometry.Orientation.Vertical && root.hasTrack && root.player.trackTitle && root.player.trackArtist && root.ringStyle !== "material"
    }

    MatusSwapText {
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.maximumWidth: Math.round(110 * Theming.paddingMultiplier)
        size: Theming.fontSizeSmall
        color: root.groupOnColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.hasTrack ? (root.player.trackArtist || "") : ""
        visible: root.orientation !== BarGeometry.Orientation.Vertical && root.hasTrack && root.player.trackArtist && root.ringStyle !== "material"
    }

    Component {
        id: filledComp

        FilledRing {
            sweep: root.sweep
            hovered: root.hoverActive
            orientation: root.orientation
            iconName: root.iconName
            accent: root.accent
            iconColor: root.iconColor
        }
    }

    Component {
        id: outlineComp

        OutlineRing {
            sweep: root.sweep
            hovered: root.hoverActive
            orientation: root.orientation
            iconName: root.iconName
            accent: root.accent
            iconColor: root.iconColor
        }
    }

    Component {
        id: materialComp

        MaterialMedia {}
    }

    Component {
        id: vinylComp

        VinylMini {}
    }

    // Material mode
    component MaterialMedia: RowLayout {
        spacing: Theming.spacing

        MatusMaskedImage {
            implicitWidth: root.materialArtSize
            implicitHeight: root.materialArtSize
            radius: width / 2
            color: Theming.withAlpha(Theming.primary, Theming.opacityHint)
            source: root.hasPlayer ? root.player.trackArtUrl : ""
            sourceSize: Qt.size(root.materialArtSize * 2, root.materialArtSize * 2)
            cache: false
            fallbackIcon: root.hasPlayer ? "music_note" : "music_off"
            fallbackIconColor: root.groupOnColor
            fallbackIconSize: Theming.iconSize
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        }

        MatusSwapText {
            Layout.maximumWidth: Math.round(110 * Theming.paddingMultiplier)
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: root.hasTrack ? MatusText.Weight.Medium : MatusText.Weight.Regular
            color: root.groupOnColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: root.hasTrack ? (root.player.trackTitle || root.player.trackArtist || "") : "No Music Playing"
            visible: root.orientation !== BarGeometry.Orientation.Vertical && (root.hasTrack ? (root.player.trackTitle !== "" || root.player.trackArtist !== "") : true)
        }

        // Control cluster (1x3 transport pill style — hidden when no player is active)
        Item {
            visible: root.orientation !== BarGeometry.Orientation.Vertical && root.hasPlayer
            implicitWidth: capsule.width
            implicitHeight: root.materialCookieSize
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                id: capsule

                anchors.centerIn: parent
                width: root.materialCookieSize + 2 * root.materialEndCap
                height: root.materialCapsuleHeight
                radius: height / 2
                color: Theming.secondaryContainer

                MatusIconButton {
                    iconName: "skip_previous"
                    buttonSize: Math.round(18 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    flat: true
                    bgColor: "transparent"
                    hoverColor: Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacityHover)
                    rippleColor: Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacityPress)
                    iconColor: Theming.secondaryContainerOn
                    hoverIconColor: Theming.secondaryContainerOn
                    clickable: root.hasPlayer
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: (root.materialEndCap - width) / 2
                    onClicked: root.player.previous()
                }

                MatusIconButton {
                    iconName: "skip_next"
                    buttonSize: Math.round(18 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    flat: true
                    bgColor: "transparent"
                    hoverColor: Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacityHover)
                    rippleColor: Theming.withAlpha(Theming.secondaryContainerOn, Theming.opacityPress)
                    iconColor: Theming.secondaryContainerOn
                    hoverIconColor: Theming.secondaryContainerOn
                    clickable: root.hasPlayer
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: (root.materialEndCap - width) / 2
                    onClicked: root.player.next()
                }
            }

            MatusIconButton {
                anchors.centerIn: parent
                iconName: root.isPlaying ? "pause" : "play_arrow"
                buttonSize: root.materialCookieSize
                iconSize: Theming.iconSize
                restShape: MaterialShape.Shape.Cookie9Sided
                morphShape: MaterialShape.Shape.Clover4Leaf
                bgColor: Theming.primary
                iconColor: Theming.primaryOn
                rippleColor: Theming.withAlpha(Theming.primaryOn, Theming.opacityHint)
                clickable: root.hasPlayer
                onClicked: root.player.togglePlaying()
            }
        }
    }

    // Filled pie-slice ring clockwise from 12 o'clock
    component FilledRing: Item {
        id: ring

        property real sweep: 0
        property bool hovered: false
        property string iconName: ""
        property color accent: Theming.primary
        property color iconColor: root.groupOnColor
        property int orientation: 0

        readonly property real ringSize: Math.round(26 * Theming.paddingMultiplier)
        readonly property real lineWidth: Math.round(2 * Theming.paddingMultiplier)
        readonly property real arcRadius: (ringSize - lineWidth) / 2
        readonly property real center: ringSize / 2
        readonly property color fillColor: Theming.withAlpha(ring.accent, 0.3)

        // Vertical keeps a square barPillHeight slot for circular group chrome
        implicitWidth: orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : ringSize
        implicitHeight: orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : ringSize

        // Track: dim full-circle backdrop for the pie to read against.
        Rectangle {
            anchors.centerIn: parent
            width: ring.ringSize
            height: width
            radius: ring.ringSize / 2
            color: Theming.withAlpha(ring.fillColor, 0.15)
        }

        // Active fill: pie wedge swept clockwise from 12 o'clock.
        Shape {
            anchors.centerIn: parent
            width: ring.ringSize
            height: width
            asynchronous: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: ring.fillColor
                strokeWidth: ring.lineWidth
                fillColor: ring.fillColor
                capStyle: ShapePath.RoundCap
                startX: ring.center
                startY: ring.center

                PathAngleArc {
                    moveToStart: false
                    centerX: ring.center
                    centerY: ring.center
                    radiusX: ring.arcRadius
                    radiusY: ring.arcRadius
                    startAngle: -90
                    sweepAngle: ring.sweep
                }
                PathLine {
                    x: ring.center
                    y: ring.center
                }
            }
        }

        MatusIcon {
            text: ring.iconName
            fill: ring.hovered || (root.isPlaying && ring.iconName === "music_note") ? 1 : 0
            color: ring.iconColor
            font.pixelSize: Theming.iconSize
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on fill {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Outline ring: value + track arcs inset by gapAngle so round caps never touch
    component OutlineRing: Item {
        id: outline

        property real sweep: 0
        property bool hovered: false
        property string iconName: ""
        property color accent: Theming.primary
        property color iconColor: root.groupOnColor
        property int orientation: 0

        readonly property real ringSize: Math.round(26 * Theming.paddingMultiplier)
        readonly property real lineWidth: Math.round(2 * Theming.paddingMultiplier)
        readonly property real arcRadius: (ringSize - lineWidth) / 2
        readonly property real center: ringSize / 2
        readonly property real gapAngle: 10

        // Vertical keeps a square barPillHeight slot for circular group chrome
        implicitWidth: orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : ringSize
        implicitHeight: orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : ringSize

        Shape {
            anchors.centerIn: parent
            width: outline.ringSize
            height: width
            asynchronous: true
            preferredRendererType: Shape.CurveRenderer

            // Value arc, inset by the gap on both ends.
            ShapePath {
                strokeColor: outline.accent
                strokeWidth: outline.lineWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: outline.center
                    centerY: outline.center
                    radiusX: outline.arcRadius
                    radiusY: outline.arcRadius
                    startAngle: -90 + outline.gapAngle
                    sweepAngle: Math.max(0, outline.sweep - outline.gapAngle * 2)
                }
            }

            // Track arc covering the remainder, inset by the gap.
            ShapePath {
                strokeColor: Theming.withAlpha(outline.accent, 0.5)
                strokeWidth: outline.lineWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: outline.center
                    centerY: outline.center
                    radiusX: outline.arcRadius
                    radiusY: outline.arcRadius
                    startAngle: -90 + outline.sweep + outline.gapAngle
                    sweepAngle: Math.max(0, 360 - outline.sweep - outline.gapAngle * 2)
                }
            }
        }

        MatusIcon {
            text: outline.iconName
            fill: outline.hovered || (root.isPlaying && outline.iconName === "music_note") ? 1 : 0
            color: outline.iconColor
            font.pixelSize: Theming.iconSize
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on fill {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Mini spinning vinyl: rotating clipped art disc + center dot.
    component VinylMini: Item {
        id: vinyl

        readonly property real discSize: Math.round(Theming.barPillHeight * 0.82)
        readonly property real centerSize: Math.round(vinyl.discSize * 0.35)
        readonly property real axleSize: Math.max(2, Math.round(4 * Theming.paddingMultiplier))
        readonly property bool hasArt: root.player ? root.player.trackArtUrl.length > 0 : false

        implicitWidth: Theming.barPillHeight
        implicitHeight: Theming.barPillHeight

        // Rotating disc
        Item {
            id: disc

            anchors.centerIn: parent
            width: vinyl.discSize
            height: vinyl.discSize
            transformOrigin: Item.Center

            RotationAnimation on rotation {
                running: vinyl.visible && (MatusOverlays.barContent?.state?.revealProgress ?? 1) > 0
                paused: !root.isPlaying
                from: 0
                to: 360
                duration: MatusMotion.scaledMs(24000)
                loops: Animation.Infinite
            }

            // Base disc for fallback color
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theming.secondaryContainer
            }

            // Circularly clipped cover art
            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                visible: vinyl.hasArt

                Image {
                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    sourceSize: Qt.size(vinyl.discSize * 2, vinyl.discSize * 2)
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: vinyl.centerSize
                height: width
                radius: width / 2
                color: Theming.shadow
                antialiasing: true
            }

            // Axle cap at exact center
            Rectangle {
                anchors.centerIn: parent
                visible: vinyl.hasArt
                width: vinyl.axleSize
                height: width
                radius: width / 2
                color: Theming.primaryOn
            }
        }

        // Fallback glyph when there is no art
        MatusIcon {
            anchors.centerIn: parent
            visible: !vinyl.hasArt
            text: "music_off"
            color: Theming.primaryOn
            font.pixelSize: Theming.iconSize
            opacity: Theming.opacityNearFull
        }
    }
}

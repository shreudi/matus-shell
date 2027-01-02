pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Morphing cookie clock widget (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    readonly property real implicitSize: 230

    readonly property bool surfaceHidden: QsWindow.window ? !QsWindow.window.visible : false

    readonly property color colBackground: Theming.withAlpha(Theming.primaryContainer, 0.95)

    readonly property color colOnBackground: root.onSurface

    readonly property color colHourHand: Theming.primary

    readonly property color colMinuteHand: Theming.tertiary

    readonly property color colSecondHand: Theming.secondary

    readonly property color colDateContainer: root.isMaterial ? Theming.secondaryContainer : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.20) : Theming.surfaceContainerHigh)

    readonly property color colOnDateContainer: root.isMaterial ? Theming.secondaryContainerOn : Theming.surfaceOn

    readonly property int clockHour: clock.date.getHours() % 12

    readonly property int clockMinute: clock.date.getMinutes()

    readonly property int clockSecond: clock.date.getSeconds()

    style: MatusConfig.backgroundWidgets.clock.cookie.style || "material"
    styleConfig: MatusConfig.backgroundWidgets.clock.cookie
    widgetScale: MatusConfig.backgroundWidgets.clock.cookie.scale ?? 1.0
    marginBaseX: root.implicitSize

    marginBaseY: root.implicitSize

    implicitWidth: implicitSize
    implicitHeight: implicitSize
    width: implicitWidth
    height: implicitHeight

    SystemClock {
        id: clock

        precision: MatusConfig.backgroundWidgets.clock.cookie.secondHandStyle !== "hide" ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Unclipped drop shadow behind cookie silhouette
    BackgroundWidgetShapeShadow {
        anchors.fill: parent
        z: -1
        active: root.showShadows && !root.surfaceHidden
        shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
        shapeRotation: cookieContainer.ambientRotation
        shadowColor: root.shadowColor
        shadowOpacity: root.shadowOpacity
        shadowBlurMax: Math.round(root.shadowBlur)
        shadowBlur: root.shadowBlurNormalized
        shadowOffsetY: root.shadowOffsetY
    }

    // Cookie shape background container with optional continuous rotation (supersampled for crisp scaling)
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            id: cookieContainer

            // Ambient spin accumulator, kept in [0, 360); unwinds back to upright on disable
            property real ambientRotation: 0

            // Settle back to the default orientation — fresh revolution from upright
            // while continuous rotation is on, animated unwind otherwise. Called on
            // the config toggle and on surface hide/reveal (spin pauses while covered).
            function settleRotation() {
                ambientSpin.stop()
                if (root.surfaceHidden)
                    return
                if (MatusConfig.backgroundWidgets.clock.cookie.constantlyRotate) {
                    ambientReset.stop()
                    ambientSpin.start()
                } else if (ambientRotation > 0.5) {
                    ambientReset.to = ambientRotation > 180 ? 360 : 0
                    ambientReset.restart()
                }
            }

            Component.onCompleted: {
                if (MatusConfig.backgroundWidgets.clock.cookie.constantlyRotate && !root.surfaceHidden)
                    ambientSpin.start()
            }

            anchors.fill: parent
            rotation: ambientRotation

            // Continuous ambient spin — always restarts from upright on enable
            RotationAnimation on ambientRotation {
                id: ambientSpin

                running: false
                duration: 30000
                from: 0
                to: 360
                loops: Animation.Infinite
            }

            // Settle to upright when switched off, taking the shortest way (360 ≡ 0)
            NumberAnimation {
                id: ambientReset

                target: cookieContainer
                property: "ambientRotation"
                duration: MatusMotion.durationLong2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasized
                onStopped: cookieContainer.ambientRotation = 0
            }

            Connections {
                function onConstantlyRotateChanged() {
                    cookieContainer.settleRotation()
                }

                target: MatusConfig.backgroundWidgets.clock.cookie
            }

            // Resume the spin (or finish the unwind) once the surface is visible again
            Connections {
                function onSurfaceHiddenChanged() {
                    cookieContainer.settleRotation()
                }

                target: root
            }

            // Loader selecting background preset container
            Loader {
                anchors.fill: parent
                sourceComponent: {
                    if (root.isMaterial)
                        return materialContainer
                    if (root.isBlur)
                        return blurContainer
                    if (root.isLiquid)
                        return liquidContainer
                    if (root.isWallpaper)
                        return wallpaperContainer
                    return null
                }
            }

            // Outer shape border overlay (rotates with cookieContainer)
            MaterialShapeBorder {
                anchors.fill: parent
                shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
                borderWidth: root.outerBorderWidth * root.renderScale
                borderColor: root.cardBorderColor
                visible: root.outerBorderWidth > 0
            }
        }
    }

    // Clock dial markings, hands and indicators (supersampled for crisp scaling)
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            anchors.fill: parent

            // Outer minute/hour dial markings
            MinuteMarks {
                anchors.fill: parent
                color: root.colOnBackground
                style: MatusConfig.backgroundWidgets.clock.cookie.dialNumberStyle
            }

            // Digital time column in the center — fade with zoom settle (grow away, shrink in)
            TimeColumn {
                anchors.centerIn: parent
                color: Theming.withAlpha(root.colOnBackground, 0.4)
                hour: root.clockHour
                minute: root.clockMinute
                opacity: MatusConfig.backgroundWidgets.clock.cookie.timeIndicators ? 1 : 0
                visible: opacity > 0
                scale: 1.4 - 0.4 * opacity

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }

                Behavior on scale {
                    MorphAnim {}
                }
            }

            // Minute hand
            FadeGroup {
                anchors.fill: parent
                shown: minuteHand.style !== "hide"

                MinuteHand {
                    id: minuteHand

                    anchors.fill: parent
                    clockMinute: root.clockMinute
                    color: root.colMinuteHand
                    style: MatusConfig.backgroundWidgets.clock.cookie.minuteHandStyle
                }
            }

            // Hour hand
            FadeGroup {
                anchors.fill: parent
                shown: hourHand.style !== "hide"

                HourHand {
                    id: hourHand

                    anchors.fill: parent
                    clockHour: root.clockHour
                    clockMinute: root.clockMinute
                    color: root.colHourHand
                    style: MatusConfig.backgroundWidgets.clock.cookie.hourHandStyle
                }
            }

            // Second hand
            FadeGroup {
                anchors.fill: parent
                shown: secondHand.style !== "hide"

                SecondHand {
                    id: secondHand

                    anchors.fill: parent
                    clockSecond: root.clockSecond
                    color: root.colSecondHand
                    style: MatusConfig.backgroundWidgets.clock.cookie.secondHandStyle
                }
            }

            // Center pivot dot
            Rectangle {
                z: 12
                anchors.centerIn: parent
                width: 10 * root.renderScale
                height: 10 * root.renderScale
                radius: 5 * root.renderScale
                color: root.colMinuteHand
            }

            // Date indicator
            FadeGroup {
                anchors.fill: parent
                shown: dateIndicator.style !== "hide"

                DateIndicator {
                    id: dateIndicator

                    anchors.fill: parent
                    color: root.colDateContainer
                    date: clock.date
                    onColor: root.colOnDateContainer
                    style: MatusConfig.backgroundWidgets.clock.cookie.dateStyle
                }
            }
        }
    }

    // Solid Material preset container
    Component {
        id: materialContainer

        Item {
            anchors.fill: parent

            MaterialShape {
                id: cookieShape

                anchors.fill: parent
                color: root.colBackground
                shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
            }
        }
    }

    // Ambient Wallpaper Preset: Wallpaper blur + surface tint masked to cookie shape
    Component {
        id: wallpaperContainer

        Item {
            anchors.fill: parent

            // Offscreen cookie shape mask
            MaterialShape {
                id: cookieWallpaperMask

                anchors.fill: parent
                visible: false
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
                color: "black"
            }

            // Wallpaper stack masked to the cookie shape
            Item {
                anchors.fill: parent
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: cookieWallpaperMask
                    maskSpreadAtMin: 1
                    maskThresholdMin: 0.5
                }

                // Content wrapper counter-rotated so wallpaper background stays upright
                Item {
                    anchors.centerIn: parent
                    width: Math.ceil(parent.width * 1.5)
                    height: Math.ceil(parent.height * 1.5)
                    rotation: -cookieContainer.ambientRotation

                    // Ambient blurred wallpaper image source
                    Image {
                        id: bgSourceWallpaper

                        anchors.fill: parent
                        source: root.wallpaperSource
                        sourceSize: Qt.size(480, 240)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        // Shared key (url + 480x240) with BackgroundWidgetBackdrop wallpaper style
                        cache: true
                        visible: false
                    }

                    // MultiEffect GPU ambient blur layer
                    MultiEffect {
                        anchors.fill: parent
                        source: bgSourceWallpaper
                        blurEnabled: true
                        blur: 1.0
                        saturation: 0.25
                        brightness: -0.20
                        visible: root.wallpaperSource !== ""
                        opacity: 0.65
                    }

                    // Dark ambient surface tint
                    Rectangle {
                        anchors.fill: parent
                        color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
                    }

                    // Wallpaper glare specular gradient overlay
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Vertical

                            GradientStop {
                                position: 0.0
                                color: Theming.withAlpha(Theming.surfaceOn, 0.14)
                            }
                            GradientStop {
                                position: 0.4
                                color: Theming.withAlpha(Theming.surfaceOn, 0.02)
                            }
                            GradientStop {
                                position: 1.0
                                color: Theming.withAlpha(Theming.shadow, 0.35)
                            }
                        }
                    }
                }
            }
        }
    }

    // Liquid Frosted Blur Preset: MatusDitherBlur masked to cookie shape
    Component {
        id: blurContainer

        Item {
            anchors.fill: parent

            // Offscreen cookie shape mask
            MaterialShape {
                id: cookieBlurMask

                anchors.fill: parent
                visible: false
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
                color: "black"
            }

            // Liquid Frosted Blur backdrop masked to cookie shape
            Item {
                anchors.fill: parent
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: cookieBlurMask
                    maskSpreadAtMin: 1
                    maskThresholdMin: 0.5
                }

                // Inside the supersampled holder layout is already ×renderScale, so the
                // shader's layout→screen factor is effectiveScale/renderScale (not effectiveScale)
                MatusDitherBlur {
                    anchors.centerIn: parent
                    width: Math.ceil(parent.width * 1.5)
                    height: Math.ceil(parent.height * 1.5)
                    rotation: -cookieContainer.ambientRotation
                    cornerRadius: 0
                    canvasX: root.visualCanvasX - (width - parent.width) / 2 * root.effectiveScale / root.renderScale
                    canvasY: root.visualCanvasY - (height - parent.height) / 2 * root.effectiveScale / root.renderScale
                    screenWidth: root.screenWidth
                    screenHeight: root.screenHeight
                    visualScale: root.effectiveScale / root.renderScale
                }
            }
        }
    }

    // Liquid Glass Preset: MatusLiquidGlass masked to cookie shape (rim disabled for non-rect silhouette)
    Component {
        id: liquidContainer

        Item {
            anchors.fill: parent

            // Offscreen cookie shape mask
            MaterialShape {
                id: cookieLiquidMask

                anchors.fill: parent
                visible: false
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape
                color: "black"
            }

            // Liquid Glass backdrop masked to cookie shape
            Item {
                anchors.fill: parent
                layer.enabled: !root.surfaceHidden && root.visible
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: cookieLiquidMask
                    maskSpreadAtMin: 1
                    maskThresholdMin: 0.5
                }

                // Counter-rotated so wallpaper refraction stays aligned with the desktop
                BackgroundWidgetLiquidGlass {
                    readonly property real _scaleFactor: Math.max(0.01, root.effectiveScale / root.renderScale)

                    anchors.centerIn: parent
                    width: Math.ceil(parent.width * 1.5)
                    height: Math.ceil(parent.height * 1.5)
                    rotation: -cookieContainer.ambientRotation
                    widgetRoot: root
                    rimEnabled: false
                    radius: 0
                    screenX: (root.visualCanvasX - (width - parent.width) / 2 * _scaleFactor) / _scaleFactor
                    screenY: (root.visualCanvasY - (height - parent.height) / 2 * _scaleFactor) / _scaleFactor
                    screenWidth: root.screenWidth / _scaleFactor
                    screenHeight: root.screenHeight / _scaleFactor
                }
            }
        }
    }

    // 300ms emphasized morph for style/geometry transitions
    component MorphAnim: NumberAnimation {
        duration: MatusMotion.durationMedium2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveEmphasized
    }

    // Opacity-fade show/hide container
    component FadeGroup: Item {
        default property alias content: fadeHolder.data

        property bool shown: true

        opacity: shown ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        Item {
            id: fadeHolder

            anchors.fill: parent
        }
    }

    // Dial marks: cardinal numbers, minimal dots, full lines, or none — crossfades between styles
    component MinuteMarks: Item {
        id: marksRoot

        property color color: Theming.primaryContainerOn
        property string style: "cardinal"

        // 12-3-6-9 big subtle hour numbers
        FadeGroup {
            anchors.fill: parent
            shown: marksRoot.style === "cardinal"

            Repeater {
                model: 4

                Item {
                    id: numRotator

                    required property int index

                    anchors.fill: parent
                    rotation: (360 / 4) * (index + 1)

                    Item {
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                            topMargin: 12 * root.renderScale
                        }
                        width: 60 * root.renderScale
                        height: 60 * root.renderScale

                        // matus-text-keep: Titan One clock numeral (font.bold on display font).
                        Text {
                            anchors.centerIn: parent
                            rotation: -numRotator.rotation
                            text: String((numRotator.index + 1) * 3)
                            color: Theming.withAlpha(marksRoot.color, 0.22)
                            font.family: Theming.fontFamilyDisplay
                            font.pixelSize: 52 * root.renderScale
                            font.bold: true
                            renderType: Text.QtRendering
                        }
                    }
                }
            }
        }

        // Minimal: 12 dots
        FadeGroup {
            anchors.fill: parent
            shown: marksRoot.style === "minimal"

            Repeater {
                model: 12

                Item {
                    required property int index

                    anchors.fill: parent
                    rotation: (360 / 12) * index

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 14 * root.renderScale
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6 * root.renderScale
                        height: 6 * root.renderScale
                        radius: 3 * root.renderScale
                        color: Theming.withAlpha(marksRoot.color, 0.6)
                    }
                }
            }
        }

        // Full hour & minute tick lines
        FadeGroup {
            anchors.fill: parent
            shown: marksRoot.style === "full"

            Repeater {
                model: 12

                Item {
                    required property int index

                    anchors.fill: parent
                    rotation: (360 / 12) * index

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 12 * root.renderScale
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12 * root.renderScale
                        height: 3 * root.renderScale
                        radius: 1.5 * root.renderScale
                        color: Theming.withAlpha(marksRoot.color, 0.6)
                    }
                }
            }

            Repeater {
                model: 60

                Item {
                    required property int index

                    visible: index % 5 !== 0
                    anchors.fill: parent
                    rotation: (360 / 60) * index

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 12 * root.renderScale
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5 * root.renderScale
                        height: 1.5 * root.renderScale
                        radius: 0.75 * root.renderScale
                        color: Theming.withAlpha(marksRoot.color, 0.3)
                    }
                }
            }
        }
    }

    // Digital time column
    component TimeColumn: Column {
        id: colRoot

        property int hour: 0
        property int minute: 0
        property color color: Theming.primaryContainerOn

        spacing: -15 * root.renderScale

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ("0" + (colRoot.hour === 0 ? 12 : colRoot.hour)).slice(-2)
            color: colRoot.color
            font.family: Theming.fontFamilyDisplay
            font.pixelSize: 70 * root.renderScale
            font.weight: Font.Medium
            font.letterSpacing: 4 * root.renderScale
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ("0" + colRoot.minute).slice(-2)
            color: colRoot.color
            font.family: Theming.fontFamilyDisplay
            font.pixelSize: 70 * root.renderScale
            font.weight: Font.Medium
            font.letterSpacing: 4 * root.renderScale
            renderType: Text.QtRendering
        }
    }

    // Hour hand — hollow is an alpha fade of the fill on a border-always rect
    component HourHand: Item {
        id: hourHandRoot

        required property int clockHour
        required property int clockMinute
        property string style: "fill"
        property color color: Theming.primary

        readonly property real handLength: 74 * root.renderScale
        readonly property real handWidth: (style === "classic" ? 10 : 20) * root.renderScale

        // Fill color fades out in the hollow style; border stays for the outlined look
        property real fillColorAlpha: style === "hollow" ? 0 : 1

        rotation: -90 + (360 / 12) * (clockHour + clockMinute / 60)

        Behavior on fillColorAlpha {
            MorphAnim {}
        }

        Behavior on rotation {
            RotationAnimation {
                direction: RotationAnimation.Clockwise
                duration: MatusMotion.durationMedium2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasized
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(parent.width / 2 - hourHandRoot.handWidth / 2)
            width: hourHandRoot.handLength
            height: hourHandRoot.handWidth
            radius: height / 2
            color: Qt.rgba(hourHandRoot.color.r, hourHandRoot.color.g, hourHandRoot.color.b, hourHandRoot.fillColorAlpha)
            border.color: hourHandRoot.color
            border.width: 4 * root.renderScale

            Behavior on x {
                MorphAnim {}
            }

            Behavior on height {
                MorphAnim {}
            }
        }
    }

    // Minute hand — classic is a flat bar: thin, low rounding, tail past the pivot
    component MinuteHand: Item {
        id: minuteHandRoot

        required property int clockMinute
        property string style: "medium"
        property color color: Theming.tertiary

        readonly property real handLength: 95 * root.renderScale
        readonly property real handWidth: (style === "bold" ? 20 : (style === "medium" ? 14 : (style === "classic" ? 5 : 6))) * root.renderScale

        rotation: -90 + (360 / 60) * clockMinute

        Behavior on rotation {
            RotationAnimation {
                direction: RotationAnimation.Clockwise
                duration: MatusMotion.durationMedium2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasized
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(parent.width / 2 - minuteHandRoot.handWidth / 2) - (minuteHandRoot.style === "classic" ? 15 * root.renderScale : 0)
            width: minuteHandRoot.handLength
            height: minuteHandRoot.handWidth
            radius: height / 2
            color: minuteHandRoot.color

            Behavior on x {
                MorphAnim {}
            }

            Behavior on height {
                MorphAnim {}
            }
        }
    }

    // Second hand — line retracts into the pivot, tip dot scales away
    component SecondHand: Item {
        id: secondHandRoot

        required property int clockSecond
        property string style: "dot"
        property color color: Theming.secondary

        readonly property real dotSize: 18 * root.renderScale

        rotation: -90 + (360 / 60) * clockSecond

        Behavior on rotation {
            RotationAnimation {
                direction: RotationAnimation.Clockwise
                duration: MatusMotion.durationMedium1
                easing.type: Easing.OutQuad
            }
        }

        // Line style
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(parent.width / 2 - root.renderScale)
            width: secondHandRoot.style === "dot" ? 0 : 95 * root.renderScale
            height: 2 * root.renderScale
            radius: root.renderScale
            color: secondHandRoot.color
            visible: width > 0

            Behavior on width {
                MorphAnim {}
            }
        }

        // Dot or satellite style
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(parent.width / 2 + 92 * root.renderScale - secondHandRoot.dotSize / 2)
            width: secondHandRoot.dotSize
            height: secondHandRoot.dotSize
            radius: secondHandRoot.dotSize / 2
            scale: secondHandRoot.style === "line" ? 0 : 1
            color: secondHandRoot.color
            visible: scale > 0

            Behavior on scale {
                MorphAnim {}
            }
        }
    }

    // Date indicator: bubble, rect, border, or hide — crossfades between styles
    component DateIndicator: Item {
        id: dateRoot

        property var date: new Date()
        property string style: "bubble"
        property color color: Theming.secondaryContainer
        property color onColor: Theming.secondaryContainerOn

        // Bubble style: Day of month top-left, Month bottom-right
        FadeGroup {
            anchors.fill: parent
            shown: dateRoot.style === "bubble"

            // Day bubble
            Item {
                z: 10
                width: 52 * root.renderScale
                height: 52 * root.renderScale
                x: 2 * root.renderScale
                y: 2 * root.renderScale

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Pentagon
                    color: root.isMaterial ? Theming.tertiaryContainer : ((root.isBlur || root.isLiquid) ? Theming.withAlpha("#ffffff", 0.22) : Theming.withAlpha(Theming.primaryContainer, 0.85))
                }

                // matus-text-keep: Titan One clock numeral (font.bold on display font).
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDate(dateRoot.date, "d")
                    color: root.isMaterial ? Theming.tertiaryContainerOn : ((root.isBlur || root.isLiquid) ? Theming.surfaceOn : Theming.primaryContainerOn)
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: 22 * root.renderScale
                    font.bold: true
                    renderType: Text.QtRendering
                }
            }

            // Month bubble
            Item {
                z: 10
                width: 52 * root.renderScale
                height: 52 * root.renderScale
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 2 * root.renderScale
                anchors.bottomMargin: 2 * root.renderScale

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Pill
                    color: root.isMaterial ? Theming.secondaryContainer : ((root.isBlur || root.isLiquid) ? Theming.withAlpha("#ffffff", 0.16) : Theming.withAlpha(Theming.secondaryContainer, 0.85))
                }

                // matus-text-keep: Titan One clock numeral (font.bold on display font).
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDate(dateRoot.date, "MM")
                    color: root.isMaterial ? Theming.secondaryContainerOn : ((root.isBlur || root.isLiquid) ? Theming.surfaceOn : Theming.secondaryContainerOn)
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: 20 * root.renderScale
                    font.bold: true
                    renderType: Text.QtRendering
                }
            }
        }

        // Rect / border style: single date badge on the right
        FadeGroup {
            anchors.fill: parent
            shown: dateRoot.style === "rect" || dateRoot.style === "border"

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 16 * root.renderScale
                width: 36 * root.renderScale
                height: 28 * root.renderScale
                radius: 6 * root.renderScale
                color: dateRoot.style === "rect" ? dateRoot.color : "transparent"
                border.color: dateRoot.style === "border" ? dateRoot.color : "transparent"
                border.width: dateRoot.style === "border" ? 2 * root.renderScale : 0

                // matus-text-keep: Titan One clock numeral (font.bold on display font).
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDate(dateRoot.date, "d")
                    color: dateRoot.onColor
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: 14 * root.renderScale
                    font.bold: true
                    renderType: Text.QtRendering
                }
            }
        }
    }
}

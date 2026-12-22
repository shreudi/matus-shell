pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Sunrise and sunset desktop widget with compact, times, and arc variants
BackgroundWidgetRoot {
    id: root

    property string variant: "arc"
    property string style: "material"
    property string backgroundColorRole: "tertiaryContainer"
    property string accentColorRole: "tertiary"
    property bool use24h: false
    property bool preview: false

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color bgColorOn: Theming.roleOnColor(root.backgroundColorRole)
    readonly property color onSurface: root.isMaterial ? root.bgColorOn : Theming.surfaceOn
    readonly property color inkDim: Theming.withAlpha(root.onSurface, 0.72)
    readonly property color inkFaint: Theming.withAlpha(root.onSurface, 0.52)
    readonly property color accentColor: root.isMaterial ? Theming.roleColor(root.accentColorRole) : Theming.tertiary
    readonly property real cornerRadius: 26

    readonly property int _parsedRise: root._parseMinutes(MatusWeatherService.sunrise)
    readonly property int _parsedSet: root._parseMinutes(MatusWeatherService.sunset)
    readonly property bool _hasLiveData: root._parsedRise >= 0 && root._parsedSet >= 0
    readonly property bool _hasData: root._hasLiveData || root.preview

    readonly property int _riseMin: root._hasLiveData ? root._parsedRise : (root.preview ? 375 : -1)
    readonly property int _setMin: root._hasLiveData ? root._parsedSet : (root.preview ? 1125 : -1)
    readonly property int _nowMin: root.preview && !root._hasLiveData ? 720 : (clock.date.getHours() * 60 + clock.date.getMinutes())
    readonly property int _dayLen: root._hasData ? root._wrap(root._setMin - root._riseMin) : 0
    readonly property bool _isUp: root._hasData && root._wrap(root._nowMin - root._riseMin) < root._dayLen
    // 0 at sunrise, 1 at sunset
    readonly property real _dayPos: root._isUp && root._dayLen > 0 ? root._wrap(root._nowMin - root._riseMin) / root._dayLen : 0
    readonly property string _nextEvent: root._isUp ? "set" : "rise"
    readonly property int _nextAt: root._hasData ? (root._isUp ? root._setMin : root._riseMin) : -1
    readonly property int _nextIn: root._hasData ? root._wrap(root._nextAt - root._nowMin) : 0

    function _wrap(m: real): int {
        return ((Math.round(m) % 1440) + 1440) % 1440
    }

    function _parseMinutes(str: string): int {
        if (!str || str === "--")
            return -1
        var parts = str.trim().split(":")
        if (parts.length < 2)
            return -1
        var h = parseInt(parts[0], 10)
        var m = parseInt(parts[1], 10)
        if (isNaN(h) || isNaN(m) || h < 0 || h > 23 || m < 0 || m > 59)
            return -1
        return h * 60 + m
    }

    function _formatClock(min: int): string {
        if (min < 0)
            return "--"
        var m = root._wrap(min)
        var h = Math.floor(m / 60)
        var mm = String(m % 60).padStart(2, "0")
        if (root.use24h)
            return String(h).padStart(2, "0") + ":" + mm
        return ((h % 12) || 12) + ":" + mm + (h < 12 ? " AM" : " PM")
    }

    function _formatSpan(min: int): string {
        if (!root._hasData)
            return "--"
        var total = Math.max(0, Math.round(min))
        var h = Math.floor(total / 60)
        var m = total % 60
        if (h === 0)
            return m + " min"
        return m === 0 ? h + " h" : h + " h " + m + " min"
    }

    implicitWidth: root.variant === "arc" ? 320 : root.cellWidth2
    implicitHeight: root.variant === "compact" ? 88 : (root.variant === "arc" ? 196 : 176)
    width: implicitWidth
    height: implicitHeight

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Backdrop matched to WeatherCard styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
    }

    // Variant content loader
    Loader {
        anchors.fill: parent
        sourceComponent: root.variant === "compact" ? compactContent : (root.variant === "times" ? timesContent : arcContent)
    }

    // Material: flat M3 tonal surface
    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: root.bgColor
        }
    }

    // Blur: real-time bokeh dither blur aligned to the wallpaper
    Component {
        id: blurBackdrop

        Item {
            anchors.fill: parent

            MatusDitherBlur {
                anchors.fill: parent
                cornerRadius: root.cornerRadius
                canvasX: root.visualCanvasX
                canvasY: root.visualCanvasY
                screenWidth: root.screenWidth
                screenHeight: root.screenHeight
                visualScale: root.effectiveScale
            }
        }
    }

    // Glass: ambient blurred wallpaper with subtle specular gradient
    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.surfaceContainer

            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(480, 240)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blur: 1.0
                saturation: 0.25
                brightness: -0.20
                visible: root.wallpaperSource !== ""
                opacity: 0.65
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha(Theming.surfaceOn, 0.10)
                    }
                    GradientStop {
                        position: 0.4
                        color: Theming.withAlpha(Theming.surfaceOn, 0.02)
                    }
                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha(Theming.scrim, 0.30)
                    }
                }
            }
        }
    }

    // Compact: next sunrise or sunset event
    Component {
        id: compactContent

        Item {
            anchors.fill: parent

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                MaterialShape {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 46
                    height: 46
                    shape: root._nextEvent === "rise" ? MaterialShape.Shape.Sunny : MaterialShape.Shape.SemiCircle
                    color: root.accentColor
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: -2

                    MatusText {
                        text: (root._nextEvent === "rise" ? "Sunrise" : "Sunset") + (root._hasData ? " · in " + root._formatSpan(root._nextIn) : "")
                        size: 13
                        weight: MatusText.Weight.Medium
                        color: root.inkDim
                    }

                    MatusText {
                        text: root._formatClock(root._nextAt)
                        size: 28
                        weight: MatusText.Weight.DemiBold
                        color: root.onSurface
                        font.features: ({
                                "tnum": 1
                            })
                    }
                }
            }
        }
    }

    // Times: sunrise over sunset with a wavy divider between
    Component {
        id: timesContent

        Item {
            anchors.fill: parent

            Repeater {
                model: ["rise", "set"]

                Item {
                    id: sunRow

                    required property string modelData
                    required property int index

                    readonly property bool isRise: sunRow.modelData === "rise"
                    readonly property bool isNext: root._nextEvent === sunRow.modelData

                    x: 18
                    y: sunRow.index === 0 ? 14 : parent.height - height - 14
                    width: parent.width - 36
                    height: 58

                    MaterialShape {
                        id: mark

                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        height: 46
                        shape: sunRow.isRise ? MaterialShape.Shape.Sunny : MaterialShape.Shape.SemiCircle
                        color: sunRow.isNext ? root.accentColor : Theming.withAlpha(root.accentColor, 0.45)
                    }

                    Column {
                        anchors.left: mark.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: -2

                        MatusText {
                            width: parent.width
                            elide: Text.ElideRight
                            text: (sunRow.isRise ? "Sunrise" : "Sunset") + (sunRow.isNext && root._hasData ? " · in " + root._formatSpan(root._nextIn) : "")
                            size: 13
                            weight: MatusText.Weight.Medium
                            color: sunRow.isNext ? root.accentColor : root.inkDim
                        }

                        MatusText {
                            text: root._formatClock(sunRow.isRise ? root._riseMin : root._setMin)
                            size: 26
                            weight: MatusText.Weight.DemiBold
                            color: root.onSurface
                            font.features: ({
                                    "tnum": 1
                                })
                        }
                    }
                }
            }

            // Static wavy divider separating sunrise and sunset rows
            MatusWavyDivider {
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 36
                height: 12
                horizontal: true
                running: false
                thickness: 2
                amplitude: 3
                frequency: Math.max(1, width / 18)
                lineColor: Theming.withAlpha(root.onSurface, 0.22)
            }
        }
    }

    // Arc: sun progress over the horizon with countdown and daylight span
    Component {
        id: arcContent

        Item {
            id: arc

            readonly property real pad: 22
            readonly property real sunSize: 32
            readonly property real horizonY: 122
            readonly property real rx: (arc.width - arc.pad * 2 - arc.sunSize) / 2
            readonly property real ry: arc.horizonY - arc.pad - arc.sunSize / 2
            readonly property real angle: Math.PI * (1 + root._dayPos)

            anchors.fill: parent

            // Upper clipped arc region and sun marker
            Item {
                width: parent.width
                height: arc.horizonY
                clip: true

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    // Dashed full sun-path arc
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theming.withAlpha(root.onSurface, 0.24)
                        strokeWidth: 2
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [2, 3]
                        capStyle: ShapePath.FlatCap

                        PathAngleArc {
                            centerX: arc.width / 2
                            centerY: arc.horizonY
                            radiusX: arc.rx
                            radiusY: arc.ry
                            startAngle: 180
                            sweepAngle: 180
                        }
                    }

                    // Solid progress segment behind the sun
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: root._isUp && root._dayPos > 0.005 ? root.accentColor : "transparent"
                        strokeWidth: 4
                        capStyle: ShapePath.RoundCap

                        PathAngleArc {
                            centerX: arc.width / 2
                            centerY: arc.horizonY
                            radiusX: arc.rx
                            radiusY: arc.ry
                            startAngle: 180
                            sweepAngle: 180 * root._dayPos
                        }
                    }
                }

                // Sun waits half-sunk at the horizon when down
                MaterialShape {
                    readonly property real cx: root._isUp ? arc.width / 2 + Math.cos(arc.angle) * arc.rx : arc.width / 2 + (root._hasData && root._wrap(root._nowMin - root._setMin) < 720 ? arc.rx : -arc.rx)
                    readonly property real cy: root._isUp ? arc.horizonY + Math.sin(arc.angle) * arc.ry : arc.horizonY

                    x: cx - width / 2
                    y: cy - height / 2
                    width: arc.sunSize
                    height: arc.sunSize
                    shape: MaterialShape.Shape.Sunny
                    color: root.accentColor
                    rotation: root._dayPos * 360
                    opacity: root._isUp ? 1.0 : 0.55
                }
            }

            // Horizon line
            Rectangle {
                x: arc.pad
                y: arc.horizonY
                width: arc.width - arc.pad * 2
                height: 1
                color: Theming.withAlpha(root.onSurface, 0.28)
            }

            // Center countdown above horizon
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: arc.horizonY - height - 12
                spacing: -2

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root._nextEvent === "set" ? "Sunset in" : "Sunrise in"
                    size: 12
                    weight: MatusText.Weight.Medium
                    color: root.inkDim
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root._formatSpan(root._nextIn)
                    size: 20
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                }
            }

            // Sunrise readout (bottom left)
            Column {
                x: arc.pad
                y: arc.horizonY + 12
                spacing: -1

                MatusText {
                    text: "Sunrise"
                    size: 12
                    weight: MatusText.Weight.Medium
                    color: root.inkDim
                }

                MatusText {
                    text: root._formatClock(root._riseMin)
                    size: 16
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                    font.features: ({
                            "tnum": 1
                        })
                }
            }

            // Daylight duration readout (bottom center)
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: arc.horizonY + 14
                spacing: -1

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root._formatSpan(root._dayLen)
                    size: 12
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "of daylight"
                    size: 11
                    weight: MatusText.Weight.Normal
                    color: root.inkFaint
                }
            }

            // Sunset readout (bottom right)
            Column {
                anchors.right: parent.right
                anchors.rightMargin: arc.pad
                y: arc.horizonY + 12
                spacing: -1

                MatusText {
                    anchors.right: parent.right
                    text: "Sunset"
                    size: 12
                    weight: MatusText.Weight.Medium
                    color: root.inkDim
                }

                MatusText {
                    anchors.right: parent.right
                    text: root._formatClock(root._setMin)
                    size: 16
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                    font.features: ({
                            "tnum": 1
                        })
                }
            }
        }
    }
}

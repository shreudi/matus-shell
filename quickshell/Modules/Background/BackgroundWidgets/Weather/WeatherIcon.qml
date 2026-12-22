pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core
import "WeatherSymbolPaths.js" as Symbols

// Two-tone animated vector weather icon built from Material Symbol path parts
Item {
    id: root

    // clear, clear-night, partly, partly-night, cloud, rain, snow, storm, fog
    property string kind: "clear"
    property real size: 48
    property color tint: Theming.tertiary
    property color cloudColor: Theming.surfaceVariantOn
    property bool animate: true

    readonly property bool _live: root.animate && MatusConfig.animation.speedScale > 0
    readonly property bool _moving: root._live && root.visible
    readonly property var _symbols: ({
            "clear": "clear_day",
            "sunny": "clear_day",
            "clear-night": "clear_night",
            "partly": "partly_cloudy_day",
            "partly-night": "partly_cloudy_night",
            "cloud": "cloud",
            "cloudy": "cloud",
            "rain": "rainy",
            "snow": "weather_snowy",
            "storm": "thunderstorm",
            "fog": "foggy"
        })
    readonly property string symbol: root._symbols[root.kind] || "cloud"
    readonly property var _parts: Symbols.parts[root._shown] || []

    // Ambient loop period (seconds); all part periods divide 120s for a seamless wrap
    readonly property int _cycleSeconds: 120
    property string _shown: ""
    property real _clock: 0

    function _wave(period: real, shift: real): real {
        return Math.sin((root._clock / period + shift) * 2 * Math.PI)
    }

    function _turn(period: real, shift: real): real {
        const v = root._clock / period + shift
        return v - Math.floor(v)
    }

    function _fall(role: string, i: int): real {
        const shift = i / Math.max(1, root._parts.length - 1)
        return role === "drop" ? root._turn(1.2, shift) : root._turn(3, shift)
    }

    function _offsetX(role: string, i: int, cy: real): real {
        if (!root._live)
            return 0
        if (role === "cloud")
            return root._shown === "cloud" ? 0.9 * root._wave(6, 0) : (/^partly/.test(root._shown) ? 0.5 * root._wave(6, 0) : 0)
        if (role === "drop")
            return 0.4 * (root._fall(role, i) - 0.5) * 3
        if (role === "flake")
            return 0.35 * root._wave(3, i * 0.37)
        if (role === "mist")
            return (cy < 19.5 ? 0.8 : -0.8) * root._wave(6, 0)
        return 0
    }

    function _offsetY(role: string, i: int): real {
        if (!root._live)
            return 0
        if (role === "drop")
            return (root._fall(role, i) - 0.5) * 3
        if (role === "flake")
            return (root._fall(role, i) - 0.5) * 2.4
        return 0
    }

    function _angle(): real {
        if (!root._live)
            return 0
        if (root._shown === "clear_day")
            return root._turn(30, 0) * 360
        if (root._shown === "clear_night")
            return 7 * root._wave(6, 0)
        return 0
    }

    function _swell(role: string): real {
        if (!root._live || role !== "ray" || root._shown !== "partly_cloudy_day")
            return 1
        return 1 + 0.07 * root._wave(3, 0)
    }

    function _ink(role: string, i: int): real {
        if (!root._live)
            return 1
        if (role === "drop" || role === "flake") {
            const t = root._fall(role, i)
            return Math.min(1, t * 4, (1 - t) * 4)
        }
        if (role === "bolt") {
            const t = root._turn(2.4, i * 0.5)
            return t < 0.05 ? 0.25 : (t < 0.1 ? 1 : (t < 0.15 ? 0.35 : 1))
        }
        return 1
    }

    implicitWidth: root.size
    implicitHeight: root.size

    onSymbolChanged: {
        if (root._shown !== "" && root._shown !== root.symbol)
            swap.restart()
    }

    Component.onCompleted: root._shown = root.symbol

    // Ambient loop clock (not a UI transition)
    NumberAnimation on _clock {
        from: 0
        to: root._cycleSeconds
        duration: root._cycleSeconds * 1000
        loops: Animation.Infinite
        running: root._moving
    }

    // Fade-swap between weather symbols on condition change
    SequentialAnimation {
        id: swap

        NumberAnimation {
            target: stage
            property: "opacity"
            to: 0
            duration: MatusMotion.durationShort3
        }

        ScriptAction {
            script: root._shown = root.symbol
        }

        NumberAnimation {
            target: stage
            property: "opacity"
            to: 1
            duration: MatusMotion.durationShort3
        }
    }

    // Scaled 24x24 vector stage
    Item {
        id: stage

        readonly property real drawn: Math.round(root.size * 1.1)

        anchors.centerIn: parent
        width: stage.drawn
        height: stage.drawn

        Item {
            width: 24
            height: 24
            transform: Scale {
                xScale: stage.drawn / 24
                yScale: stage.drawn / 24
            }

            Repeater {
                model: root._parts.length

                Shape {
                    id: part

                    required property int index

                    readonly property var spec: root._parts[part.index] || ["", "", 12, 12]
                    readonly property string role: part.spec[0]

                    x: root._offsetX(part.role, part.index, part.spec[3])
                    y: root._offsetY(part.role, part.index)
                    width: 24
                    height: 24
                    rotation: root._angle()
                    scale: root._swell(part.role)
                    opacity: root._ink(part.role, part.index)
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: part.role === "cloud" || part.role === "mist" ? root.cloudColor : root.tint

                        PathSvg {
                            path: part.spec[1]
                        }
                    }
                }
            }
        }
    }
}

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

// Multi-variant weather desktop widget (compact, current, details, forecast, hourly)
BackgroundWidgetRoot {
    id: root

    property string variant: "current"
    property string style: "material"
    property string backgroundColorRole: "primaryContainer"
    property string accentColorRole: "primary"
    property bool preview: false

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color bgColorOn: Theming.roleOnColor(root.backgroundColorRole)
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)
    readonly property real cornerRadius: 26

    // Ambient rotation period for the current-variant badge (not a UI transition)
    readonly property int _badgeSpinMs: 90000
    readonly property color _inkColor: root.isMaterial ? root.bgColorOn : Theming.surfaceOn
    readonly property color _inkDim: Theming.withAlpha(root._inkColor, 0.72)
    readonly property color _inkFaint: Theming.withAlpha(root._inkColor, 0.52)
    readonly property color _detailBadgeFill: Theming.withAlpha(root.accentColor, root.isMaterial ? 0.22 : 0.28)
    readonly property color _detailDividerColor: root.isMaterial ? Theming.withAlpha(root._inkColor, 0.28) : Theming.withAlpha(root.accentColor, 0.65)

    readonly property bool _hasLiveData: MatusWeatherService.temperature !== "" && MatusWeatherService.temperature !== "--"
    readonly property bool _useSample: root.preview && !root._hasLiveData
    readonly property bool _ready: root._hasLiveData || root.preview
    readonly property bool _isLoading: !root._ready && MatusWeatherService.loading

    readonly property var _sampleDaily: [
        {
            "date": "",
            "label": "Today",
            "high": "21°",
            "low": "12°",
            "weatherCode": 2,
            "precipProb": 20
        },
        {
            "date": "",
            "label": "",
            "high": "23°",
            "low": "13°",
            "weatherCode": 0,
            "precipProb": 0
        },
        {
            "date": "",
            "label": "",
            "high": "18°",
            "low": "11°",
            "weatherCode": 61,
            "precipProb": 70
        },
        {
            "date": "",
            "label": "",
            "high": "17°",
            "low": "10°",
            "weatherCode": 3,
            "precipProb": 30
        },
        {
            "date": "",
            "label": "",
            "high": "20°",
            "low": "11°",
            "weatherCode": 1,
            "precipProb": 10
        },
        {
            "date": "",
            "label": "",
            "high": "16°",
            "low": "9°",
            "weatherCode": 80,
            "precipProb": 60
        }
    ]

    readonly property var _sampleHourly: [19, 20, 20, 19, 17, 15, 14, 13, 13, 12, 12, 13, 15, 17, 19, 20, 21, 20, 19].map(function (t, i) {
        return {
            "time": "",
            "temp": t + "°",
            "weatherCode": i > 6 && i < 12 ? 0 : 2,
            "isDay": i < 5 || i > 12,
            "precipProb": 10
        }
    })

    readonly property string _place: {
        if (root._useSample)
            return "Here"
        const loc = MatusWeatherService.location || ""
        const first = loc.split(",")[0].trim()
        return first !== "" ? first : "Here"
    }
    readonly property string _temp: root._useSample ? "19°" : root._bareTemp(MatusWeatherService.temperature)
    readonly property string _feelsLike: root._useSample ? "18°" : root._bareTemp(MatusWeatherService.feelsLike)
    readonly property string _condition: root._useSample ? "Partly cloudy" : (MatusWeatherService.condition || "")
    readonly property string _description: root._useSample ? "partly cloudy" : ((MatusWeatherService.description || MatusWeatherService.condition || "").toLowerCase())
    readonly property bool _isDay: root._useSample ? true : MatusWeatherService.isDay
    readonly property string _precipitation: root._useSample ? "0.2 mm" : (MatusWeatherService.precipitation !== "" ? MatusWeatherService.precipitation : "--")
    readonly property string _cloudCover: root._useSample ? "42%" : (MatusWeatherService.cloudCover !== "" ? MatusWeatherService.cloudCover : "--")
    readonly property string _humidity: root._useSample ? "58%" : (MatusWeatherService.humidity || "--")
    readonly property string _windSpeed: root._useSample ? "11 km/h" : (MatusWeatherService.windSpeed || "--")
    readonly property var _daily: root._useSample ? root._sampleDaily : (MatusWeatherService.dailyForecast || [])
    readonly property var _hourlyRaw: root._useSample ? root._sampleHourly : (MatusWeatherService.hourlyForecast || [])
    readonly property var _today: root._daily.length > 0 ? root._daily[0] : null
    readonly property string _high: root._today && root._today.high ? root._bareTemp(root._today.high) : "--"
    readonly property string _low: root._today && root._today.low ? root._bareTemp(root._today.low) : "--"
    readonly property string _precipProb: root._today && root._today.precipProb !== undefined && root._today.precipProb !== null ? (root._today.precipProb + "%") : "--"

    readonly property string _currentKind: {
        if (root._useSample)
            return "partly"
        const code = root._hourlyRaw.length > 0 ? root._hourlyRaw[0].weatherCode : undefined
        return root.kindFor(code, root._isDay, MatusWeatherService.weatherEffect)
    }

    readonly property var _hours: {
        const out = []
        for (let i = 0; i < root._hourlyRaw.length && out.length < 7; i += 3)
            out.push(root._hourlyRaw[i])
        return out
    }

    readonly property var _detailLines: [
        {
            "text": "Feels like " + root._feelsLike,
            "alpha": 0.95
        },
        {
            "text": "Low: " + root._low + " | High: " + root._high,
            "alpha": 0.85
        },
        {
            "text": "Precipitation: " + root._precipitation,
            "alpha": 0.75
        },
        {
            "text": "Humidity: " + root._humidity,
            "alpha": 0.75
        },
        {
            "text": "Clouds: " + root._cloudCover,
            "alpha": 0.75
        },
        {
            "text": "Wind: " + root._windSpeed,
            "alpha": 0.75
        }
    ]

    function kindFor(code: var, isDay: bool, effect: string): string {
        const n = Number(code)
        if (code !== undefined && code !== null && code !== "" && !isNaN(n)) {
            if (n >= 95)
                return "storm"
            if ((n >= 71 && n <= 77) || n === 85 || n === 86)
                return "snow"
            if ((n >= 51 && n <= 67) || (n >= 80 && n <= 82))
                return "rain"
            if (n === 45 || n === 48)
                return "fog"
            if (n === 3)
                return "cloud"
            if (n === 1 || n === 2)
                return isDay ? "partly" : "partly-night"
            if (n === 0)
                return isDay ? "clear" : "clear-night"
        }
        const e = (effect || "").toLowerCase()
        if (e.includes("thunder") || e.includes("storm"))
            return "storm"
        if (e.includes("snow"))
            return "snow"
        if (e.includes("rain") || e.includes("drizzle"))
            return "rain"
        if (e.includes("fog") || e.includes("mist"))
            return "fog"
        if (e.includes("partly"))
            return isDay ? "partly" : "partly-night"
        if (e.includes("cloud") || e.includes("overcast"))
            return "cloud"
        return isDay ? "clear" : "clear-night"
    }

    function _bareTemp(str: string): string {
        if (!str || str === "--")
            return "--"
        return str.replace(/°[CF]/i, "°").trim()
    }

    function _parseTempNum(str: string): real {
        const v = parseFloat(str)
        return isNaN(v) ? 0 : v
    }

    function _dayName(d: var, offset: int): string {
        if (offset === 0)
            return "Today"
        if (d && d.label && d.label !== "")
            return d.label
        if (d && d.date && d.date !== "") {
            const parsed = new Date(d.date + "T12:00")
            if (!isNaN(parsed.getTime()))
                return parsed.toLocaleDateString(Qt.locale(), "ddd")
        }
        const fake = new Date()
        fake.setDate(fake.getDate() + offset)
        return fake.toLocaleDateString(Qt.locale(), "ddd")
    }

    function _hourName(h: var, idx: int): string {
        if (idx === 0)
            return "Now"
        const raw = h && h.time ? String(h.time).trim() : ""
        if (raw === "")
            return (idx * 3) + "h"
        if (/^\d{1,2}:\d{2}/.test(raw))
            return raw.slice(0, 5)
        const parsed = new Date(raw)
        if (!isNaN(parsed.getTime()))
            return parsed.toLocaleTimeString(Qt.locale(), "HH:00")
        return raw
    }

    implicitWidth: {
        if (root.variant === "compact")
            return 196
        if (root.variant === "details")
            return 420
        if (root.variant === "forecast")
            return 320
        if (root.variant === "hourly")
            return 360
        return 264
    }
    implicitHeight: {
        if (root.variant === "compact")
            return 96
        if (root.variant === "details")
            return 224
        if (root.variant === "forecast")
            return 232
        if (root.variant === "hourly")
            return 188
        return 168
    }
    width: implicitWidth
    height: implicitHeight

    // Backdrop matched to SunWidget styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
    }

    // Loading and empty state
    Column {
        visible: !root._ready
        anchors.centerIn: parent
        spacing: 8

        MaterialLoadingIndicator {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root._isLoading
            loading: root._isLoading
            implicitSize: 36
            containerColor: Theming.withAlpha(root._inkColor, 0.12)
            shapeColor: root.accentColor
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root._isLoading ? "Fetching weather" : "Weather unavailable"
            size: 13
            weight: MatusText.Weight.Medium
            color: root._inkDim
        }
    }

    // Variant content loader
    Loader {
        anchors.fill: parent
        active: root._ready
        sourceComponent: {
            if (root.variant === "compact")
                return compactContent
            if (root.variant === "details")
                return detailsContent
            if (root.variant === "forecast")
                return forecastContent
            if (root.variant === "hourly")
                return hourlyContent
            return currentContent
        }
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
                cache: false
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

    // Compact: 60x60 scalloped badge with icon, temperature, and condition
    Component {
        id: compactContent

        Item {
            anchors.fill: parent

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Item {
                    width: 60
                    height: 60

                    MaterialShape {
                        anchors.fill: parent
                        shape: MaterialShape.Shape.Cookie9Sided
                        color: Theming.withAlpha(root._inkColor, 0.1)
                    }

                    WeatherIcon {
                        anchors.centerIn: parent
                        size: 44
                        kind: root._currentKind
                        tint: root.accentColor
                        cloudColor: root._inkColor
                        animate: !root.preview
                    }
                }

                Column {
                    width: parent.width - 72
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: -2

                    MatusText {
                        text: root._temp
                        size: 28
                        weight: MatusText.Weight.DemiBold
                        color: root._inkColor
                        font.features: ({
                                "tnum": 1
                            })
                    }

                    MatusText {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root._condition
                        size: 12
                        weight: MatusText.Weight.Normal
                        color: root._inkDim
                    }
                }
            }
        }
    }

    // Current: large temperature with rotating sunny badge
    Component {
        id: currentContent

        Item {
            anchors.fill: parent

            // Rotating scalloped weather badge
            Item {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.top: parent.top
                anchors.topMargin: 12
                width: 96
                height: 96

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Sunny
                    color: Theming.withAlpha(root._inkColor, 0.1)

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: root._badgeSpinMs
                        loops: Animation.Infinite
                        running: root.visible && !root.preview
                    }
                }

                WeatherIcon {
                    anchors.centerIn: parent
                    size: 72
                    kind: root._currentKind
                    tint: root.accentColor
                    cloudColor: root._inkColor
                    animate: !root.preview
                }
            }

            // Location header
            MatusText {
                x: 20
                y: 16
                width: parent.width - 132
                elide: Text.ElideRight
                text: root._place
                size: 14
                weight: MatusText.Weight.Medium
                color: root._inkDim
            }

            // Primary temperature readout
            MatusText {
                x: 16
                anchors.bottom: descCol.top
                anchors.bottomMargin: -8
                text: root._temp
                size: 64
                weight: MatusText.Weight.DemiBold
                color: root._inkColor
                font.features: ({
                        "tnum": 1
                    })
            }

            // Condition and high/low summary
            Column {
                id: descCol

                x: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 0

                MatusText {
                    text: root._condition
                    size: 14
                    weight: MatusText.Weight.Medium
                    color: root._inkColor
                }

                MatusText {
                    text: "High " + root._high + " · Low " + root._low
                    size: 12
                    weight: MatusText.Weight.Normal
                    color: root._inkDim
                }
            }
        }
    }

    // Details: dashboard-style summary beside wavy divider and stacked detail lines
    Component {
        id: detailsContent

        Item {
            id: detail

            readonly property real split: 164

            anchors.fill: parent

            // Left column: location, expressive badge, and hero temperature
            Column {
                x: 24
                width: detail.split - 64
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                MatusText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root._place
                    size: 14
                    weight: MatusText.Weight.DemiBold
                    color: Theming.withAlpha(root._inkColor, 0.85)
                }

                Item {
                    width: 68
                    height: 68

                    MaterialShape {
                        anchors.fill: parent
                        shape: MaterialShape.Shape.Cookie9Sided
                        color: root._detailBadgeFill
                    }

                    WeatherIcon {
                        anchors.centerIn: parent
                        size: 46
                        kind: root._currentKind
                        tint: root.accentColor
                        cloudColor: root._inkColor
                        animate: !root.preview
                    }
                }

                MatusText {
                    text: root._temp
                    size: 44
                    weight: MatusText.Weight.DemiBold
                    color: root._inkColor
                    font.features: ({
                            "tnum": 1
                        })
                }
            }

            // Static vertical wavy divider matching DashboardWeather hero
            MatusWavyDivider {
                x: detail.split - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: detail.height - 40
                horizontal: false
                running: false
                thickness: 2
                amplitude: 3
                frequency: 6.0
                lineColor: root._detailDividerColor
            }

            // Right column: stacked editorial detail lines mirroring WeatherHeroDetails
            Column {
                x: detail.split + 40
                width: detail.width - x - 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                MatusText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root._description
                    size: 18
                    weight: MatusText.Weight.Medium
                    color: root._inkColor
                }

                Repeater {
                    model: root._detailLines

                    MatusText {
                        id: detailLine

                        required property var modelData

                        width: parent.width
                        elide: Text.ElideRight
                        text: detailLine.modelData.text
                        size: 14
                        weight: MatusText.Weight.Medium
                        color: Theming.withAlpha(root._inkColor, detailLine.modelData.alpha)
                    }
                }
            }
        }
    }

    // Forecast: current header and 5-day temperature range bars
    Component {
        id: forecastContent

        Item {
            id: fc

            readonly property var nextDays: root._daily.slice(1, 6)
            readonly property real lo: {
                let m = 999
                for (let i = 0; i < fc.nextDays.length; i++)
                    m = Math.min(m, root._parseTempNum(fc.nextDays[i].low))
                return fc.nextDays.length > 0 ? m : 0
            }
            readonly property real hi: {
                let m = -999
                for (let i = 0; i < fc.nextDays.length; i++)
                    m = Math.max(m, root._parseTempNum(fc.nextDays[i].high))
                return fc.nextDays.length > 0 ? m : 1
            }

            anchors.fill: parent
            anchors.margins: 16

            // Header with current icon, temperature, condition, and place
            Row {
                id: fcHead

                spacing: 10

                WeatherIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 46
                    kind: root._currentKind
                    tint: root.accentColor
                    cloudColor: root._inkColor
                    animate: !root.preview
                }

                MatusText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root._temp
                    size: 32
                    weight: MatusText.Weight.DemiBold
                    color: root._inkColor
                    font.features: ({
                            "tnum": 1
                        })
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter

                    MatusText {
                        text: root._condition
                        size: 14
                        weight: MatusText.Weight.Medium
                        color: root._inkColor
                    }

                    MatusText {
                        text: root._place
                        size: 12
                        weight: MatusText.Weight.Normal
                        color: root._inkDim
                    }
                }
            }

            // 5-day range list
            Column {
                anchors.top: fcHead.bottom
                anchors.topMargin: 10
                width: parent.width
                spacing: 2

                Repeater {
                    model: fc.nextDays

                    Item {
                        id: dayRow

                        required property var modelData
                        required property int index

                        readonly property real minVal: root._parseTempNum(dayRow.modelData.low)
                        readonly property real maxVal: root._parseTempNum(dayRow.modelData.high)

                        width: parent.width
                        height: 26

                        MatusText {
                            width: 40
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: root._dayName(dayRow.modelData, dayRow.index + 1)
                            size: 13
                            weight: MatusText.Weight.Medium
                            color: root._inkColor
                        }

                        WeatherIcon {
                            x: 42
                            anchors.verticalCenter: parent.verticalCenter
                            size: 22
                            animate: false
                            kind: root.kindFor(dayRow.modelData.weatherCode, true, dayRow.modelData.icon || "")
                            tint: root.accentColor
                            cloudColor: root._inkDim
                        }

                        MatusText {
                            x: 72
                            width: 32
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: root._bareTemp(dayRow.modelData.low)
                            size: 12
                            weight: MatusText.Weight.Medium
                            color: root._inkDim
                            font.features: ({
                                    "tnum": 1
                                })
                        }

                        // Proportional range bar inside the 5-day min/max window
                        Rectangle {
                            x: 112
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 112 - 40
                            height: 6
                            radius: 3
                            color: Theming.withAlpha(root._inkColor, 0.12)

                            Rectangle {
                                readonly property real span: Math.max(1, fc.hi - fc.lo)

                                x: parent.width * (dayRow.minVal - fc.lo) / span
                                width: Math.max(6, parent.width * Math.max(0, dayRow.maxVal - dayRow.minVal) / span)
                                height: parent.height
                                radius: 3
                                color: root.accentColor
                            }
                        }

                        MatusText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root._bareTemp(dayRow.modelData.high)
                            size: 12
                            weight: MatusText.Weight.DemiBold
                            color: root._inkColor
                            font.features: ({
                                    "tnum": 1
                                })
                        }
                    }
                }
            }
        }
    }

    // Hourly: smooth cubic Bezier curve over 7 three-hour samples
    Component {
        id: hourlyContent

        Item {
            id: hr

            readonly property var temps: root._hours.map(function (h) {
                return root._parseTempNum(h.temp)
            })
            readonly property real lo: hr.temps.length > 0 ? Math.min.apply(null, hr.temps) : 0
            readonly property real hi: hr.temps.length > 0 ? Math.max.apply(null, hr.temps) : 1
            readonly property real colW: (hr.width - 32) / Math.max(1, root._hours.length)

            function yAt(i: int): real {
                const span = Math.max(1, hr.hi - hr.lo)
                return 62 + (1 - (hr.temps[i] - hr.lo) / span) * 34
            }

            anchors.fill: parent

            MatusText {
                x: 18
                y: 14
                width: parent.width - 120
                elide: Text.ElideRight
                text: (root._condition !== "" ? root._condition + " · " : "") + root._temp
                size: 14
                weight: MatusText.Weight.Medium
                color: root._inkColor
            }

            MatusText {
                anchors.right: parent.right
                anchors.rightMargin: 18
                y: 14
                text: root._place
                size: 12
                weight: MatusText.Weight.Medium
                color: root._inkDim
            }

            // Temperature curve
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                visible: hr.temps.length > 1

                ShapePath {
                    strokeColor: root.accentColor
                    strokeWidth: 3
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin

                    PathSvg {
                        path: {
                            let d = ""
                            for (let i = 0; i < hr.temps.length; i++) {
                                const x = 16 + hr.colW * (i + 0.5)
                                const y = hr.yAt(i)
                                if (i === 0) {
                                    d = "M" + x + " " + y
                                } else {
                                    const px = 16 + hr.colW * (i - 0.5)
                                    const py = hr.yAt(i - 1)
                                    d += " C" + (px + hr.colW / 2) + " " + py + " " + (x - hr.colW / 2) + " " + y + " " + x + " " + y
                                }
                            }
                            return d
                        }
                    }
                }
            }

            // Sample columns
            Repeater {
                model: root._hours

                Item {
                    id: hourCol

                    required property var modelData
                    required property int index

                    x: 16 + hr.colW * hourCol.index
                    width: hr.colW
                    height: hr.height

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: hr.yAt(hourCol.index) - 22
                        text: root._bareTemp(hourCol.modelData.temp)
                        size: 12
                        weight: MatusText.Weight.DemiBold
                        color: root._inkColor
                        font.features: ({
                                "tnum": 1
                            })
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: hr.yAt(hourCol.index) - 4
                        width: 8
                        height: 8
                        radius: 4
                        color: root.accentColor
                    }

                    WeatherIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: hourLabel.top
                        anchors.bottomMargin: 2
                        size: 24
                        animate: false
                        kind: root.kindFor(hourCol.modelData.weatherCode, hourCol.modelData.isDay !== undefined ? hourCol.modelData.isDay : root._isDay, hourCol.modelData.icon || "")
                        tint: root.accentColor
                        cloudColor: root._inkDim
                    }

                    MatusText {
                        id: hourLabel

                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        text: root._hourName(hourCol.modelData, hourCol.index)
                        size: 11
                        weight: MatusText.Weight.Medium
                        color: hourCol.index === 0 ? root.accentColor : root._inkDim
                    }
                }
            }
        }
    }
}

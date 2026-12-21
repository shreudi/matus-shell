pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Open-Meteo weather service backed by the matus daemon.
Item {
    id: root

    enum TestMode {
        Off,
        ClearDay,
        ClearNight,
        Clouds,
        Rain,
        Snow,
        Thunderstorm,
        Fog
    }
    property int testMode: MatusWeatherService.TestMode.Off

    readonly property bool testActive: testMode !== MatusWeatherService.TestMode.Off

    // Per-mode fixtures; `night: null` falls through to the live value.
    readonly property var testFixtures: [null,
        {
            temp: "26°C",
            feels: "28°C",
            icon: "clear_day",
            desc: "Clear",
            night: false
        },
        {
            temp: "17°C",
            feels: "16°C",
            icon: "clear_night",
            desc: "Clear",
            night: true
        },
        {
            temp: "20°C",
            feels: "19°C",
            icon: "cloud",
            desc: "Overcast",
            night: null
        },
        {
            temp: "16°C",
            feels: "15°C",
            icon: "rainy",
            desc: "Rainy",
            night: null
        },
        {
            temp: "-2°C",
            feels: "-5°C",
            icon: "cloudy_snowing",
            desc: "Snowing",
            night: null
        },
        {
            temp: "19°C",
            feels: "18°C",
            icon: "thunderstorm",
            desc: "Thunderstorm",
            night: null
        },
        {
            temp: "14°C",
            feels: "13°C",
            icon: "foggy",
            desc: "Foggy",
            night: null
        }
    ]
    readonly property var testFixture: testActive ? testFixtures[testMode] : null

    property bool loading: true
    // Canonical daemon unit is Celsius; unit conversion happens here so every surface re-lays out from one setting.
    readonly property string weatherUnit: {
        var u = MatusConfig.services.weather.unit || "celsius"
        return u === "fahrenheit" ? u : "celsius"
    }

    property string temperature: testFixture ? formatTemp(parseCelsius(testFixture.temp), root.weatherUnit, "--") : formatTemp(root.liveTemperatureCelsius, root.weatherUnit, "--")
    property string location: testActive ? "Tokyo" : liveLocation
    property string condition: testFixture ? testFixture.desc : liveCondition
    property string iconName: testFixture ? testFixture.icon : liveIconName
    property string humidity: testActive ? "62%" : liveHumidity
    property string windSpeed: testActive ? "14 km/h" : liveWindSpeed
    property string feelsLike: testFixture ? formatTemp(parseCelsius(testFixture.feels), root.weatherUnit, "") : formatTemp(root.liveFeelsLikeCelsius, root.weatherUnit, "")
    property string precipitation: testActive ? "1.2 mm" : livePrecipitation
    property string cloudCover: testActive ? "64%" : liveCloudCover
    property string pressure: testActive ? "1013 hPa" : livePressure
    property string sunrise: ""
    property string sunset: ""

    // Day/night: the clear-sky fixtures force it, the rest fall through live
    property bool isDay: {
        if (testFixture && testFixture.night !== null)
            return !testFixture.night
        return liveIsDay
    }
    property string description: testFixture ? testFixture.desc : liveDescription
    property string lastFetchedLocation: ""

    // Daemon payloads are always Celsius; kept canonical and formatted on read.
    property real liveTemperatureCelsius: NaN
    property string liveLocation: ""
    property string liveCondition: ""
    property string liveIconName: "cloud"
    property string liveHumidity: ""
    property string liveWindSpeed: ""
    property real liveFeelsLikeCelsius: NaN
    property string livePrecipitation: ""
    property string liveCloudCover: ""
    property string livePressure: ""
    property bool liveIsDay: true
    property string liveDescription: ""
    property int lastFetchedAt: 0

    property var liveHourlyRaw: []
    property var liveDailyRaw: []

    property var hourlyForecast: buildHourly(root.weatherUnit)
    property var dailyForecast: buildDaily(root.weatherUnit)

    readonly property string weatherEffect: {
        const icon = (iconName || "").toLowerCase()
        const desc = (description || "").toLowerCase()
        if (icon.includes("thunder") || desc.includes("thunder"))
            return "thunderstorm"
        if (icon.includes("snow") || desc.includes("snow"))
            return "snow"
        if (icon.includes("rain") || desc.includes("rain") || desc.includes("drizzle"))
            return "rain"
        if (icon.includes("fog") || desc.includes("fog"))
            return "fog"
        if (icon.includes("cloud") || desc.includes("overcast"))
            return "clouds"
        return "clear"
    }

    property bool _initialStaleRefreshSent: false

    function parseCelsius(text) {
        var value = parseFloat(text)
        return isNaN(value) ? NaN : value
    }

    // Daemon strings are already rounded integers, so conversion happens after rounding (at most 1 unit error).
    function formatTemp(celsius, unit, fallback) {
        if (isNaN(celsius))
            return fallback
        if (unit === "fahrenheit")
            return Math.round(celsius * 9 / 5 + 32) + "°F"
        return Math.round(celsius) + "°C"
    }

    // Hourly/daily cells print a bare degree (no unit letter) for both scales.
    function formatTempBare(celsius, unit) {
        if (isNaN(celsius))
            return "--"
        if (unit === "fahrenheit")
            return Math.round(celsius * 9 / 5 + 32) + "°"
        return Math.round(celsius) + "°"
    }

    function buildHourly(unit) {
        var result = []
        for (var i = 0; i < root.liveHourlyRaw.length; i++) {
            var hour = root.liveHourlyRaw[i]
            result.push({
                time: hour.time,
                temp: formatTempBare(parseCelsius(hour.temp), unit),
                weatherCode: hour.weatherCode,
                icon: hour.icon,
                isDay: hour.isDay,
                precipProb: hour.precipProb
            })
        }
        return result
    }

    function buildDaily(unit) {
        var result = []
        for (var i = 0; i < root.liveDailyRaw.length; i++) {
            var day = root.liveDailyRaw[i]
            result.push({
                date: day.date,
                label: day.label,
                high: formatTempBare(parseCelsius(day.high), unit),
                low: formatTempBare(parseCelsius(day.low), unit),
                weatherCode: day.weatherCode,
                icon: day.icon,
                precipProb: day.precipProb
            })
        }
        return result
    }

    function fetchWeather() {
        root.loading = true
        var loc = MatusConfig.services.weather.location.trim()
        root.lastFetchedLocation = loc
        MatusDaemonService.send("fetch_weather", {
            "location": loc,
            "force": true
        })
    }

    function syncWeather() {
        var loc = MatusConfig.services.weather.location.trim()
        root.lastFetchedLocation = loc
        if (MatusDaemonService.isConnected) {
            MatusDaemonService.send("get_weather", {
                "location": loc
            })
        }
    }

    Component.onCompleted: {
        if (testActive)
            MatusLogger.warn("Wx", "Test mode active — weather data is fake")
        MatusDaemonService.subscribe("weather", function (data) {
            if (!data)
                return

            // Fetch failed or no data yet: daemon will retry on poller
            if (!data.temperature || data.temperature === "" || data.temperature === "--") {
                root.loading = false
                return
            }

            root.liveTemperatureCelsius = parseCelsius(data.temperature)
            root.liveLocation = data.location || ""
            root.liveCondition = data.condition || ""
            root.liveDescription = data.description || ""
            root.liveIconName = data.iconName || "cloud"
            root.liveHumidity = data.humidity || ""
            root.liveWindSpeed = data.windSpeed || ""
            root.liveFeelsLikeCelsius = data.feelsLike ? parseCelsius(data.feelsLike) : NaN
            root.livePrecipitation = data.precipitation || ""
            root.liveCloudCover = data.cloudCover || ""
            root.livePressure = data.pressure || ""
            root.sunrise = data.sunrise || ""
            root.sunset = data.sunset || ""
            root.liveIsDay = data.isDay ?? true
            root.liveHourlyRaw = data.hourlyForecast || []
            root.liveDailyRaw = data.dailyForecast || []
            root.lastFetchedAt = data.fetchedAt || 0
            root.loading = false
            MatusLogger.log("Wx", "Updated: " + root.temperature + " " + root.liveDescription + " @ " + root.liveLocation)

            // If initial data is stale (> 30m), ensure a fresh update is requested
            var ageSec = data.fetchedAt ? Math.floor(Date.now() / 1000) - data.fetchedAt : 0
            if (ageSec >= 1800 && !root._initialStaleRefreshSent) {
                root._initialStaleRefreshSent = true
                MatusLogger.log("Wx", "Cached data is " + Math.round(ageSec / 60) + "m old, refreshing")
                root.fetchWeather()
            } else if (ageSec < 1800) {
                root._initialStaleRefreshSent = false
            }
        })
        MatusDaemonService.subscribeConnected(function () {
            root.syncWeather()
        })
    }

    Timer {
        id: staleCheckTimer

        interval: 300000
        repeat: true
        running: MatusDaemonService.isConnected
        onTriggered: {
            if (root.lastFetchedAt > 0) {
                var ageSec = Math.floor(Date.now() / 1000) - root.lastFetchedAt
                if (ageSec >= 1800) {
                    MatusLogger.log("Wx", "Cached data is " + Math.round(ageSec / 60) + "m old, refreshing")
                    root.fetchWeather()
                }
            }
        }
    }

    Connections {
        function onLocationChanged() {
            var loc = MatusConfig.services.weather.location.trim()
            if (loc !== root.lastFetchedLocation) {
                MatusLogger.log("Wx", "Location config changed to: " + (loc || "(auto)"))
                root.fetchWeather()
            }
        }

        target: MatusConfig.services.weather
    }

    Connections {
        function onConfigLoadedChanged() {
            if (MatusConfig.configLoaded) {
                var loc = MatusConfig.services.weather.location.trim()
                if (loc !== root.lastFetchedLocation) {
                    MatusLogger.log("Wx", "Config loaded with location: " + (loc || "(auto)"))
                    root.fetchWeather()
                }
            }
        }

        target: MatusConfig
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components

// fillWidth avoids a circular width binding against the positioner
ColumnLayout {
    Layout.fillWidth: true
    spacing: Math.round(2 * Theming.spacingMultiplier)

    HubSectionHeader {
        text: "Weather"
    }

    WeatherFormatIllustrator {
        first: true
        last: false
    }

    MatusConnectedRow {
        first: false
        last: false
        interactive: false
        iconName: "thermostat"
        title: "Temperature units"
        subtitle: "Convert all weather temperatures"
        active: true

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Celsius", "Fahrenheit"]
                currentIndex: MatusConfig.services.weather.unit === "fahrenheit" ? 1 : 0
                onSelected: function (index) {
                    const unit = index === 1 ? "fahrenheit" : "celsius"
                    MatusConfig.services.weather.unit = unit
                    MatusLogger.log("Set", "Weather temperature units: " + unit)
                }
            }
        ]
    }

    MatusTextInputRow {
        first: false
        last: true
        iconName: "location_on"
        title: "Weather location"
        subtitle: "Leave empty to auto-detect, or enter a city name"
        placeholderText: "City name"
        active: isModified
        inputText: MatusConfig.services.weather.location
        commitOnFocusLoss: true
        isModified: MatusConfig.services.weather.location !== ""
        onTextSubmitted: function (text) {
            MatusConfig.services.weather.location = text
            MatusWeatherService.fetchWeather()
            MatusLogger.log("Set", "Weather location: " + MatusConfig.services.weather.location)
        }
        onResetClicked: {
            MatusConfig.services.weather.location = ""
            MatusWeatherService.fetchWeather()
            MatusLogger.log("Set", "Reset weather location")
        }
    }
}

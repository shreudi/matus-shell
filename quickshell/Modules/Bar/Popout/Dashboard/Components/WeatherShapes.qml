pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Services
import qs.Components.Shapes

// Maps live weather condition and day/night to an M3 shape preset
QtObject {
    function heroPreset(): int {
        switch (MatusWeatherService.weatherEffect) {
        case "clear":
            return MatusWeatherService.isDay ? MaterialShape.Shape.Sunny : MaterialShape.Shape.Cookie9Sided
        case "clouds":
            return MaterialShape.Shape.Puffy
        case "rain":
            return MaterialShape.Shape.Pentagon
        case "snow":
            return MaterialShape.Shape.Cookie6Sided
        case "thunderstorm":
            return MaterialShape.Shape.Boom
        case "fog":
            return MaterialShape.Shape.Puffy
        default:
            return MaterialShape.Shape.Cookie9Sided
        }
    }
}

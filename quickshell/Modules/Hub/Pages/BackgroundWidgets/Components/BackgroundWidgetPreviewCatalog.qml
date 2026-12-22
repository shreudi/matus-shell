pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Shapes
import qs.Modules.Background.BackgroundWidgets.Calendar as CalendarWidgets
import qs.Modules.Background.BackgroundWidgets.Clock as ClockWidgets
import qs.Modules.Background.BackgroundWidgets.CustomPersonal as CustomPersonalWidgets
import qs.Modules.Background.BackgroundWidgets.Media as MediaWidgets
import qs.Modules.Background.BackgroundWidgets.Productivity as ProductivityWidgets
import qs.Modules.Background.BackgroundWidgets.System as SystemWidgets
import qs.Modules.Background.BackgroundWidgets.Weather as WeatherWidgets

// Live-preview factory for the shared catalog; pins Material backdrop and default color roles for Hub/drawer consistency while inheriting non-color widget config.
Item {
    id: root

    readonly property Component cCookieClock: Component {
        ClockWidgets.CookieClock {
            style: "material"
            widgetScale: 1.0
        }
    }
    readonly property Component cPixelClock: Component {
        ClockWidgets.PixelClock {
            softColorRole: "primary"
            boldColorRole: "inverseSurface"
            widgetScale: 1.0
        }
    }
    readonly property Component cStackedClock: Component {
        ClockWidgets.StackedClock {
            timeColorRole: "primary"
            labelColorRole: "inverseSurface"
            widgetScale: 1.0
        }
    }
    readonly property Component cSmoothClock: Component {
        ClockWidgets.SmoothClock {}
    }
    readonly property Component cPosterClock: Component {
        ClockWidgets.PosterClock {
            backgroundColorRole: "surface"
            textColorRole: "inverseSurface"
            widgetScale: 1.0
        }
    }
    readonly property Component cShapeClock: Component {
        ClockWidgets.ShapeClock {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cOvalClock: Component {
        ClockWidgets.OvalClock {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cStackedCardClock: Component {
        ClockWidgets.StackedCardClock {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cWorldClock: Component {
        ClockWidgets.WorldClock {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cWeatherPill: Component {
        WeatherWidgets.WeatherPill {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cWeatherCard: Component {
        WeatherWidgets.WeatherCard {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
        }
    }
    readonly property Component cWeatherSun: Component {
        WeatherWidgets.SunWidget {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            preview: true
            widgetScale: 1.0
        }
    }
    readonly property Component cWeatherWidget: Component {
        WeatherWidgets.WeatherWidget {
            style: "material"
            backgroundColorRole: "primaryContainer"
            accentColorRole: "primary"
            widgetScale: 1.0
            preview: true
        }
    }
    readonly property Component cCalendar: Component {
        CalendarWidgets.CalendarWidget {
            style: "material"
            widgetScale: 1.0
        }
    }
    readonly property Component cMedia: Component {
        MediaWidgets.MediaWidget {
            style: "material"
            preview: true
            widgetScale: 1.0
        }
    }
    readonly property Component cVisualiser: Component {
        MediaWidgets.BackgroundVisualiser {
            preview: true
            colorRole: "inverse"
        }
    }
    readonly property Component cLyrics: Component {
        MediaWidgets.LyricsWidget {
            preview: true
            fontSize: 20
            size: "medium"
            showBackground: true
            backgroundType: "default"
            alignment: "center"
            invertColors: false
        }
    }
    readonly property Component cTodo: Component {
        ProductivityWidgets.TodoWidget {
            style: "material"
            widgetScale: 1.0
        }
    }
    readonly property Component cNotes: Component {
        ProductivityWidgets.NotesWidget {
            style: "material"
            widgetScale: 1.0
        }
    }
    readonly property Component cTimers: Component {
        ProductivityWidgets.TimersWidget {
            style: "material"
            vertical: false
            widgetScale: 1.0
        }
    }
    readonly property Component cResources: Component {
        SystemWidgets.ResourcesWidget {
            style: "material"
            vertical: false
            cardType: "cpu"
            widgetScale: 1.0
        }
    }
    readonly property Component cExpressiveResources: Component {
        SystemWidgets.ExpressiveResourcesWidget {
            style: "material"
            vertical: false
            cardType: "cpu"
            widgetScale: 1.0
        }
    }
    readonly property Component cAtAGlance: Component {
        CustomPersonalWidgets.AtAGlance {
            greetingColorRole: "primary"
            dateColorRole: "inverseSurface"
            contentColorRole: "inverseSurface"
        }
    }
    readonly property Component cCustomText: Component {
        CustomPersonalWidgets.CustomTextWidget {
            textColorRole: ""
            widgetScale: 1.0
        }
    }
    readonly property Component cUserCard: Component {
        CustomPersonalWidgets.UserCardWidget {
            style: "material"
            preview: true
            widgetScale: 1.0
        }
    }
    readonly property Component cSticker: Component {
        CustomPersonalWidgets.StickerWidget {
            widgetSize: 200
            outlineWidth: 8
            glowColor: "white"
            editMode: false
            widgetScale: 1.0
        }
    }
    // Shape placeholders: primary-container silhouette with a watermark
    // slot where the pinned image would go
    readonly property Component cShape: Component {
        Item {
            id: shapePlaceholder

            property string shapeString: ""

            implicitWidth: 200
            implicitHeight: 200

            MaterialShape {
                anchors.fill: parent
                shapeString: shapePlaceholder.shapeString
                color: Theming.primaryContainer
            }

            MaterialWatermark {
                anchors.centerIn: parent
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.35)
            }
        }
    }
    readonly property Component cRoundedShape: Component {
        Rectangle {
            implicitWidth: 200
            implicitHeight: 200
            radius: 24
            color: Theming.primaryContainer

            MaterialWatermark {
                anchors.centerIn: parent
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.35)
            }
        }
    }
    // Home representative for Images: placeholder in a cookie shape
    readonly property Component cAvatarShape: Component {
        ClippingMaterialShape {
            implicitWidth: 200
            implicitHeight: 200
            shape: "Cookie12Sided"
            color: Theming.primaryContainer

            MaterialWatermark {
                anchors.centerIn: parent
                color: Theming.withAlpha(Theming.primaryContainerOn, 0.35)
            }
        }
    }

    function categoryIcon(category) {
        var icons = {
            "Clocks": "schedule",
            "Weather": "partly_cloudy_day",
            "Calendar": "calendar_month",
            "Media": "music_note",
            "Productivity": "checklist",
            "System": "memory",
            "Personal": "palette",
            "Images": "image"
        }
        return icons[category] || ""
    }

    // Home-card representative registry id per category (Images uses a shape silhouette)
    function representative(category) {
        var reps = {
            "Clocks": "clock.cookie",
            "Weather": "weather.card.1x1",
            "Calendar": "calendar.1x1",
            "Media": "media.2x2",
            "Productivity": "todo.1x1",
            "System": "resources",
            "Personal": "usercard.2x2"
        }
        return reps[category] || ""
    }

    function sizeLabel(entry) {
        if (!entry || !entry.id)
            return ""
        var parts = entry.id.split(".")
        var last = parts[parts.length - 1]
        return /^\d+x\d+$/.test(last) ? last.replace("x", "×") : ""
    }

    function _sizeMode(entry) {
        var parts = entry.id.split(".")
        var last = parts[parts.length - 1]
        return /^\d+x\d+$/.test(last) ? last : "1x1"
    }

    function _resolveShapeSpec(shape) {
        if (shape === "Rounded")
            return {
                comp: root.cRoundedShape,
                props: ({})
            }
        return {
            comp: root.cShape,
            props: {
                "shapeString": shape
            }
        }
    }

    function _resolvePreviewSpec(entry) {
        if (!entry)
            return null
        var id = entry.id
        if (id === "clock.cookie")
            return {
                comp: root.cCookieClock,
                props: ({})
            }
        if (id === "clock.pixel")
            return {
                comp: root.cPixelClock,
                props: ({})
            }
        if (id === "clock.stacked")
            return {
                comp: root.cStackedClock,
                props: ({})
            }
        if (id === "clock.smooth")
            return {
                comp: root.cSmoothClock,
                props: ({})
            }
        if (id === "clock.poster")
            return {
                comp: root.cPosterClock,
                props: ({})
            }
        if (id === "clock.shape")
            return {
                comp: root.cShapeClock,
                props: ({})
            }
        if (id === "clock.oval")
            return {
                comp: root.cOvalClock,
                props: ({})
            }
        if (id === "clock.stackedCard")
            return {
                comp: root.cStackedCardClock,
                props: ({})
            }
        if (id === "clock.world")
            return {
                comp: root.cWorldClock,
                props: ({})
            }
        if (id === "weather.pill")
            return {
                comp: root.cWeatherPill,
                props: ({})
            }
        if (id.indexOf("weather.card.") === 0)
            return {
                comp: root.cWeatherCard,
                props: {
                    "sizeMode": root._sizeMode(entry)
                }
            }
        if (id.indexOf("weather.sun.") === 0)
            return {
                comp: root.cWeatherSun,
                props: {
                    "variant": id.split(".")[2] || "arc"
                }
            }
        if (id.indexOf("weather.widget.") === 0)
            return {
                comp: root.cWeatherWidget,
                props: {
                    "variant": id.split(".")[2] || "current"
                }
            }
        if (id.indexOf("calendar.") === 0)
            return {
                comp: root.cCalendar,
                props: {
                    "sizeMode": root._sizeMode(entry)
                }
            }
        if (id.indexOf("media.") === 0) {
            var mediaVariant = id.split(".")[1] || "1x1"
            return {
                comp: root.cMedia,
                props: {
                    "sizeMode": mediaVariant
                }
            }
        }
        if (id === "lyrics")
            return {
                comp: root.cLyrics,
                props: ({})
            }
        if (id.indexOf("todo.") === 0)
            return {
                comp: root.cTodo,
                props: {
                    "sizeMode": root._sizeMode(entry)
                }
            }
        if (id.indexOf("notes.") === 0)
            return {
                comp: root.cNotes,
                props: {
                    "sizeMode": root._sizeMode(entry)
                }
            }
        if (id === "timers")
            return {
                comp: root.cTimers,
                props: ({})
            }
        if (id === "resources")
            return {
                comp: root.cResources,
                props: ({})
            }
        if (id === "expressiveResources")
            return {
                comp: root.cExpressiveResources,
                props: ({})
            }
        if (id === "atAGlance")
            return {
                comp: root.cAtAGlance,
                props: ({})
            }
        if (id === "customText")
            return {
                comp: root.cCustomText,
                props: ({})
            }
        if (id.indexOf("usercard.") === 0)
            return {
                comp: root.cUserCard,
                props: {
                    "sizeMode": root._sizeMode(entry)
                }
            }
        if (id === "sticker")
            return {
                comp: root.cSticker,
                props: ({})
            }
        if (id === "customImage")
            return {
                comp: root.cAvatarShape,
                props: ({})
            }
        if (id === "visualiser")
            return {
                comp: root.cVisualiser,
                props: ({})
            }
        return null
    }

    function incubateShapePreview(shape, parent) {
        var spec = root._resolveShapeSpec(shape)
        return spec.comp.incubateObject(parent, spec.props)
    }

    // Incubates a bare preview widget for a registry entry; null = caller shows an icon fallback
    function incubatePreview(entry, parent) {
        var spec = root._resolvePreviewSpec(entry)
        return spec ? spec.comp.incubateObject(parent, spec.props) : null
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    // Search metadata for the Background Widgets chapter — colocated with the pages it describes.
    readonly property var entries: [
        {
            route: "widgets",
            section: "DESKTOP WIDGETS",
            title: "Enable background widgets",
            subtitle: "Load background widgets on the desktop",
            keywords: "desktop widgets background canvas enabled",
            controlType: "toggle",
            iconName: "widgets",
            configKey: "backgroundWidgets.enabled"
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Widget style",
            subtitle: "One preset for every widget. Per-widget overrides show as Custom.",
            keywords: "widget style preset wallpaper material blur global",
            controlType: "nav"
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Enable shadows",
            subtitle: "Cast a soft drop shadow behind widget cards and shapes",
            keywords: "widget shadow drop shadow elevation depth global enable",
            controlType: "toggle",
            iconName: "shadow",
            configKey: "backgroundWidgets.showShadows"
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Enable borders",
            subtitle: "Outline widget frames and cards globally across all presets",
            keywords: "widget borders outline hairline global override wallpaper material blur enable",
            controlType: "toggle",
            iconName: "border_outer",
            configKey: "backgroundWidgets.showBorders"
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Border thickness",
            subtitle: "Outer widget frame width (inner cards stay 1 px)",
            keywords: "widget border thickness width stroke outer frame",
            controlType: "slider",
            iconName: "line_weight",
            configKey: "backgroundWidgets.borderWidth",
            from: 1,
            to: 6,
            unit: " px",
            defaultValue: 1
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Border opacity",
            subtitle: "Transparency of the widget border outline",
            keywords: "widget border opacity alpha transparency outline",
            controlType: "slider",
            iconName: "opacity",
            configKey: "backgroundWidgets.borderOpacity",
            from: 0.05,
            to: 1.0,
            step: 0.01,
            unit: "%",
            defaultValue: 0.32
        },
        {
            route: "widgets",
            section: "GLOBAL STYLES",
            title: "Border colour",
            subtitle: "Theme palette role used for widget outlines",
            keywords: "widget border color colour role outline primary secondary tertiary surfaceOn",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.borderColorRole",
            options: ["outlineVariant", "outline", "primary", "secondary", "tertiary", "surfaceOn", "primaryContainer", "surfaceContainerHighest"]
        },
        {
            route: "widgets/cookie-clock",
            section: "WIDGETS",
            title: "Cookie Clock",
            keywords: "cookie clock time shape material morphing dial",
            controlType: "nav",
            iconName: "schedule"
        },
        {
            route: "widgets/pixel-clock",
            section: "WIDGETS",
            title: "Pixel Clock",
            keywords: "pixel clock digital dot digits typography",
            controlType: "nav",
            iconName: "dialpad"
        },
        {
            route: "widgets/stacked-clock",
            section: "WIDGETS",
            title: "Stacked Clock",
            keywords: "stacked clock typography day time text",
            controlType: "nav",
            iconName: "view_agenda"
        },
        {
            route: "widgets/smooth-clock",
            section: "WIDGETS",
            title: "Smooth Clock",
            keywords: "smooth clock lockscreen digital date weather",
            controlType: "nav",
            iconName: "access_time"
        },
        {
            route: "widgets/weather-pill",
            section: "WIDGETS",
            title: "Weather Pill",
            keywords: "weather pill temperature condition compact",
            controlType: "nav",
            iconName: "cloud"
        },
        {
            route: "widgets/weather-card",
            section: "WIDGETS",
            title: "Weather Card",
            keywords: "weather card forecast multi metric detailed",
            controlType: "nav",
            iconName: "partly_cloudy_day"
        },
        {
            route: "widgets/weather-sun",
            section: "WIDGETS",
            title: "Sun & Daylight",
            keywords: "weather sun sunrise sunset daylight arc times compact",
            controlType: "nav",
            iconName: "wb_twilight"
        },
        {
            route: "widgets/weather-widget",
            section: "WIDGETS",
            title: "Weather Widgets",
            keywords: "weather widget compact current details forecast hourly",
            controlType: "nav",
            iconName: "partly_cloudy_day"
        },
        {
            route: "widgets/at-a-glance",
            section: "WIDGETS",
            title: "At a Glance",
            keywords: "glance greeting date quote weather media ambient",
            controlType: "nav",
            iconName: "dashboard"
        },
        {
            route: "widgets/calendar",
            section: "WIDGETS",
            title: "Calendar",
            keywords: "calendar month grid date agenda",
            controlType: "nav",
            iconName: "calendar_today"
        },
        {
            route: "widgets/todo",
            section: "WIDGETS",
            title: "Todo Checklist",
            keywords: "todo tasks checklist list items done",
            controlType: "nav",
            iconName: "checklist"
        },
        {
            route: "widgets/notes",
            section: "WIDGETS",
            title: "Sticky Notes",
            keywords: "notes sticky scratchpad memo text editor",
            controlType: "nav",
            iconName: "description"
        },
        {
            route: "widgets/timers",
            section: "WIDGETS",
            title: "Productivity Timers",
            keywords: "timer stopwatch countdown pomodoro alarm time",
            controlType: "nav",
            iconName: "hourglass_bottom"
        },
        {
            route: "widgets/resources",
            section: "WIDGETS",
            title: "System Resources",
            keywords: "resources cpu ram memory gpu disk battery monitor hardware",
            controlType: "nav",
            iconName: "memory"
        },
        {
            route: "widgets/expressive-resources",
            section: "WIDGETS",
            title: "Expressive Resources",
            keywords: "expressive resources shapes floating cpu ram memory gpu disk battery monitor hardware",
            controlType: "nav",
            iconName: "shapes"
        },
        {
            route: "widgets/media",
            section: "WIDGETS",
            title: "Media Player",
            keywords: "media player music album art lyrics track desktop",
            controlType: "nav",
            iconName: "music_note"
        },
        {
            route: "widgets/visualiser",
            section: "WIDGETS",
            title: "Audio Visualiser",
            keywords: "visualiser visualizer audio cava spectrum bars glow desktop",
            controlType: "nav",
            iconName: "graphic_eq"
        },
        {
            route: "widgets/images",
            section: "WIDGETS",
            title: "Custom Images",
            keywords: "images photos pictures pinned desktop custom",
            controlType: "nav",
            iconName: "image"
        },
        {
            route: "widgets/custom-text",
            section: "WIDGETS",
            title: "Custom Text",
            keywords: "custom text free desktop typography",
            controlType: "nav",
            iconName: "title"
        },
        {
            route: "widgets/user-card",
            section: "WIDGETS",
            title: "User Card",
            keywords: "user card profile avatar greeting session",
            controlType: "nav",
            iconName: "person"
        },
        {
            route: "widgets/stickers",
            section: "WIDGETS",
            title: "Stickers",
            keywords: "stickers pictures pin desktop fun",
            controlType: "nav",
            iconName: "note"
        },
        {
            route: "widgets/lyrics",
            section: "WIDGETS",
            title: "Image Converter",
            keywords: "image converter format convert webp png jpg drop",
            controlType: "nav",
            iconName: "transform"
        },
        {
            route: "widgets/category",
            section: "WIDGETS",
            title: "Lyrics",
            keywords: "lyrics synced karaoke music song lrc",
            controlType: "nav",
            iconName: "lyrics"
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Cookie clock",
            subtitle: "M3 Expressive morphing cookie dial",
            keywords: "cookie clock enabled morphing dial time",
            controlType: "toggle",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.cookie.enabled"
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Cookie preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "cookie style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.clock.cookie.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Dial style",
            subtitle: "Numeral markers or clean dial silhouette",
            keywords: "cookie dial numerals markers minimal cardinal",
            controlType: "option",
            iconName: "dialpad",
            configKey: "backgroundWidgets.clock.cookie.dialNumberStyle",
            options: ["full", "cardinal", "minimal", "none"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Hour hand",
            subtitle: "Width and visual weight of the hour hand",
            keywords: "cookie hour hand fill hollow classic hide",
            controlType: "option",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.cookie.hourHandStyle",
            options: ["fill", "hollow", "classic", "hide"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Minute hand",
            subtitle: "Width and visual weight of the minute hand",
            keywords: "cookie minute hand medium bold thin classic hide",
            controlType: "option",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.cookie.minuteHandStyle",
            options: ["medium", "bold", "thin", "classic", "hide"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Second hand",
            subtitle: "Continuous sweep, stepping or hidden second hand",
            keywords: "cookie second hand dot line sweep hide",
            controlType: "option",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.cookie.secondHandStyle",
            options: ["dot", "line", "classic", "hide"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Date style",
            subtitle: "Date chip format and container shape",
            keywords: "cookie date chip bubble rect border hide",
            controlType: "option",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.clock.cookie.dateStyle",
            options: ["bubble", "rect", "border", "hide"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Cookie shape",
            subtitle: "M3 Expressive morphing cookie lobe count",
            keywords: "cookie shape lobe gem pentagon sunny clover heart pill circle square",
            controlType: "option",
            iconName: "shapes",
            configKey: "backgroundWidgets.clock.cookie.shape",
            options: ["Gem", "Cookie4Sided", "Pentagon", "Cookie7Sided", "Cookie9Sided", "Cookie12Sided", "Circle", "Square", "Sunny", "Clover4Leaf", "Heart", "Pill"]
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Time indicators",
            subtitle: "Digital time readout inside the clock dial",
            keywords: "cookie digital time readout indicators",
            controlType: "toggle",
            iconName: "more_horiz",
            configKey: "backgroundWidgets.clock.cookie.timeIndicators"
        },
        {
            route: "widgets/cookie-clock",
            section: "COOKIE CLOCK",
            title: "Rotate shape",
            subtitle: "Slow continuous rotation of the outer cookie lobe shape",
            keywords: "cookie rotate spin continuous lobe",
            controlType: "toggle",
            iconName: "rotate_right",
            configKey: "backgroundWidgets.clock.cookie.constantlyRotate"
        },
        {
            route: "widgets/pixel-clock",
            section: "PIXEL CLOCK",
            title: "Pixel clock",
            subtitle: "Google Pixel-style large digit typography",
            keywords: "pixel clock enabled digits typography",
            controlType: "toggle",
            iconName: "pin",
            configKey: "backgroundWidgets.clock.pixel.enabled"
        },
        {
            route: "widgets/pixel-clock",
            section: "PIXEL CLOCK",
            title: "Digit layout",
            subtitle: "Stacked 2x2 grid or single horizontal row",
            keywords: "pixel layout vertical horizontal grid stacked",
            controlType: "option",
            iconName: "swap_vert",
            configKey: "backgroundWidgets.clock.pixel.orientation",
            options: ["vertical", "horizontal"]
        },
        {
            route: "widgets/pixel-clock",
            section: "PIXEL CLOCK",
            title: "Soft color",
            subtitle: "Tonal role for dimmed digits and secondary elements",
            keywords: "pixel color role soft dimmed palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.clock.pixel.softColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/pixel-clock",
            section: "PIXEL CLOCK",
            title: "Bold color",
            subtitle: "Tonal role for active digits and high-emphasis elements",
            keywords: "pixel color role bold active palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.clock.pixel.boldColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/pixel-clock",
            section: "PIXEL CLOCK",
            title: "Typography",
            subtitle: "Display typeface for digit rendering",
            keywords: "pixel font typeface gsans titan digits",
            controlType: "option",
            iconName: "text_fields",
            configKey: "backgroundWidgets.clock.pixel.font",
            options: ["gsans", "titan"]
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Stacked clock",
            subtitle: "Stacked day and time text layout",
            keywords: "stacked clock enabled day time",
            controlType: "toggle",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.stacked.enabled"
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Date stack",
            subtitle: "Weekday and ordinal day above the time",
            keywords: "stacked date weekday ordinal show",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.clock.stacked.showDate"
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Time color",
            subtitle: "Matugen role for digits",
            keywords: "stacked time color role digits palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.clock.stacked.timeColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Label color",
            subtitle: "Matugen role for date and day labels",
            keywords: "stacked label color role date palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.clock.stacked.labelColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Alignment",
            subtitle: "Text alignment of the stacked elements",
            keywords: "stacked alignment left center right text",
            controlType: "option",
            iconName: "format_align_left",
            configKey: "backgroundWidgets.clock.stacked.alignment",
            options: ["left", "center", "right"]
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Time font weight",
            subtitle: "Weight applied to the time digits",
            keywords: "stacked time font weight light regular medium bold",
            controlType: "option",
            iconName: "format_bold",
            configKey: "backgroundWidgets.clock.stacked.fontWeight",
            options: ["light", "regular", "medium", "bold"]
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Label font weight",
            subtitle: "Weight applied to date and secondary text",
            keywords: "stacked label font weight secondary text",
            controlType: "option",
            iconName: "format_bold",
            configKey: "backgroundWidgets.clock.stacked.labelFontWeight",
            options: ["light", "regular", "medium", "bold"]
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Time size",
            subtitle: "Pixel size of the time and day number",
            keywords: "stacked time size pixel font",
            controlType: "slider",
            iconName: "format_size",
            configKey: "backgroundWidgets.clock.stacked.fontSize",
            from: 40,
            to: 200,
            unit: " px",
            defaultValue: 84
        },
        {
            route: "widgets/stacked-clock",
            section: "STACKED CLOCK",
            title: "Label size",
            subtitle: "Pixel size of the weekday and meridian text",
            keywords: "stacked label size weekday meridian",
            controlType: "slider",
            iconName: "format_size",
            configKey: "backgroundWidgets.clock.stacked.labelFontSize",
            from: 20,
            to: 100,
            unit: " px",
            defaultValue: 42
        },
        {
            route: "widgets/smooth-clock",
            section: "SMOOTH CLOCK",
            title: "Smooth clock",
            subtitle: "Lockscreen-style digital clock layout",
            keywords: "smooth clock enabled lockscreen digital",
            controlType: "toggle",
            iconName: "schedule",
            configKey: "backgroundWidgets.clock.smooth.enabled"
        },
        {
            route: "widgets/smooth-clock",
            section: "SMOOTH CLOCK",
            title: "Date & weather",
            subtitle: "Show date and live weather information alongside time",
            keywords: "smooth date weather show live",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.clock.smooth.showDateAndWeather"
        },
        {
            route: "widgets/poster-clock",
            section: "POSTER CLOCK",
            title: "Poster clock",
            subtitle: "Tall stacked bold hour and minute digits",
            keywords: "poster clock enabled tall bold condensed stacked",
            controlType: "toggle",
            iconName: "format_bold",
            configKey: "backgroundWidgets.clock.poster.enabled"
        },
        {
            route: "widgets/poster-clock",
            section: "POSTER CLOCK",
            title: "Translucent card",
            subtitle: "Show a subtle rounded backdrop behind the digits",
            keywords: "poster clock card backdrop translucent",
            controlType: "toggle",
            iconName: "rounded_corner",
            configKey: "backgroundWidgets.clock.poster.showCard"
        },
        {
            route: "widgets/shape-clock",
            section: "SHAPE CLOCK",
            title: "Shape clock",
            subtitle: "Time and date inside an expressive wavy shape",
            keywords: "shape clock enabled cookie wavy",
            controlType: "toggle",
            iconName: "cookie",
            configKey: "backgroundWidgets.clock.shape.enabled"
        },
        {
            route: "widgets/shape-clock",
            section: "SHAPE CLOCK",
            title: "Widget backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "shape clock backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.clock.shape.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/oval-clock",
            section: "OVAL CLOCK",
            title: "Oval clock",
            subtitle: "Circular clock face with a pill time band",
            keywords: "oval clock enabled circle pill band",
            controlType: "toggle",
            iconName: "radio_button_unchecked",
            configKey: "backgroundWidgets.clock.oval.enabled"
        },
        {
            route: "widgets/oval-clock",
            section: "OVAL CLOCK",
            title: "Widget backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "oval clock backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.clock.oval.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/stacked-card-clock",
            section: "STACKED CARD CLOCK",
            title: "Stacked card clock",
            subtitle: "Rounded card with stacked hours over minutes and date",
            keywords: "stacked card clock enabled rounded digits",
            controlType: "toggle",
            iconName: "splitscreen",
            configKey: "backgroundWidgets.clock.stackedCard.enabled"
        },
        {
            route: "widgets/stacked-card-clock",
            section: "STACKED CARD CLOCK",
            title: "Widget backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "stacked card clock backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.clock.stackedCard.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/world-clock",
            section: "WORLD CLOCK",
            title: "World clock",
            subtitle: "Synced with the Dashboard world clock cities",
            keywords: "world clock enabled cities timezone offset",
            controlType: "toggle",
            iconName: "public",
            configKey: "backgroundWidgets.clock.world.enabled"
        },
        {
            route: "widgets/weather-pill",
            section: "WEATHER PILL",
            title: "Weather pill",
            subtitle: "Compact circular weather pill tile",
            keywords: "weather pill enabled compact circular",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.pill.enabled"
        },
        {
            route: "widgets/weather-pill",
            section: "WEATHER PILL",
            title: "Pill backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "weather pill backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.weather.pill.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/weather-pill",
            section: "WEATHER PILL",
            title: "Pill background",
            subtitle: "Matugen role for the pill surface",
            keywords: "weather pill background color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.pill.backgroundColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-pill",
            section: "WEATHER PILL",
            title: "Pill accent",
            subtitle: "Matugen role for the condition icon and temperature",
            keywords: "weather pill accent color role icon temperature palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.pill.accentColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Weather Card 1×1",
            subtitle: "Show the 1×1 weather card on the desktop",
            keywords: "weather card 1x1 1×1 enabled desktop widget",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.card.v1x1.enabled"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Weather Card 1×2",
            subtitle: "Show the 1×2 weather card on the desktop",
            keywords: "weather card 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.card.v1x2.enabled"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Weather Card 1×3",
            subtitle: "Show the 1×3 weather card on the desktop",
            keywords: "weather card 1x3 1×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.card.v1x3.enabled"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Weather Card 2×3",
            subtitle: "Show the 2×3 weather card on the desktop",
            keywords: "weather card 2x3 2×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.card.v2x3.enabled"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Card backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "weather card backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.weather.card.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Card background",
            subtitle: "Matugen role for the card surface",
            keywords: "weather card background color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.card.backgroundColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-card",
            section: "WEATHER CARD",
            title: "Card accent",
            subtitle: "Matugen role for temperature, icons and highlights",
            keywords: "weather card accent color role highlights palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.card.accentColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Sun Compact",
            subtitle: "Show the next sunrise or sunset countdown pill",
            keywords: "sun sunrise sunset compact enabled desktop widget weather",
            controlType: "toggle",
            iconName: "wb_twilight",
            configKey: "backgroundWidgets.weather.sun.compact.enabled"
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Sun Times",
            subtitle: "Show sunrise and sunset stacked with a wavy divider",
            keywords: "sun sunrise sunset times wavy divider enabled desktop widget weather",
            controlType: "toggle",
            iconName: "wb_sunny",
            configKey: "backgroundWidgets.weather.sun.times.enabled"
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Sun Arc",
            subtitle: "Show the sun path arc, countdown, and daylight duration",
            keywords: "sun sunrise sunset arc daylight path enabled desktop widget weather",
            controlType: "toggle",
            iconName: "routine",
            configKey: "backgroundWidgets.weather.sun.arc.enabled"
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Widget backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "sun widget backdrop style wallpaper material blur weather",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.weather.sun.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Widget background",
            subtitle: "Matugen role for the card surface",
            keywords: "sun widget background color role palette weather",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.sun.backgroundColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-sun",
            section: "SUN & DAYLIGHT",
            title: "Widget accent",
            subtitle: "Matugen role for sun icons, arc progress, and highlights",
            keywords: "sun widget accent color role highlights palette weather",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.sun.accentColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Compact",
            subtitle: "Show the compact weather temperature and condition pill",
            keywords: "weather compact temperature condition pill enabled desktop widget",
            controlType: "toggle",
            iconName: "thermostat",
            configKey: "backgroundWidgets.weather.widget.compact.enabled"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Current",
            subtitle: "Show current temperature, condition, and high/low summary",
            keywords: "weather current temperature condition summary enabled desktop widget",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.weather.widget.current.enabled"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Details",
            subtitle: "Show detailed weather metrics including humidity and wind",
            keywords: "weather details humidity wind metrics enabled desktop widget",
            controlType: "toggle",
            iconName: "water_drop",
            configKey: "backgroundWidgets.weather.widget.details.enabled"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Forecast",
            subtitle: "Show the multi-day weather forecast overview",
            keywords: "weather forecast multi-day daily enabled desktop widget",
            controlType: "toggle",
            iconName: "calendar_month",
            configKey: "backgroundWidgets.weather.widget.forecast.enabled"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Hourly",
            subtitle: "Show the hourly temperature and condition timeline",
            keywords: "weather hourly timeline temperature enabled desktop widget",
            controlType: "toggle",
            iconName: "schedule",
            configKey: "backgroundWidgets.weather.widget.hourly.enabled"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Widget backdrop",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "weather widget backdrop style wallpaper material blur",
            controlType: "option",
            iconName: "blur_on",
            configKey: "backgroundWidgets.weather.widget.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Widget background",
            subtitle: "Matugen role for the card surface",
            keywords: "weather widget background color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.widget.backgroundColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/weather-widget",
            section: "WEATHER WIDGETS",
            title: "Widget accent",
            subtitle: "Matugen role for weather icons, metrics, and highlights",
            keywords: "weather widget accent color role highlights palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.weather.widget.accentColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "At a glance",
            subtitle: "Greeting, date and rotating quote on the desktop",
            keywords: "glance enabled greeting date quote desktop",
            controlType: "toggle",
            iconName: "widgets",
            configKey: "backgroundWidgets.atAGlance.enabled"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Greeting line",
            subtitle: "Time-of-day greeting above the date",
            keywords: "glance greeting hello time of day",
            controlType: "toggle",
            iconName: "waving_hand",
            configKey: "backgroundWidgets.atAGlance.showGreeting"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Date line",
            subtitle: "Full weekday and month-day date",
            keywords: "glance date weekday month show",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.atAGlance.showDate"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Rotating content",
            subtitle: "Bluetooth battery or a time-of-day quote, shown when weather isn't",
            keywords: "glance quote battery rotating content bluetooth",
            controlType: "toggle",
            iconName: "format_quote",
            configKey: "backgroundWidgets.atAGlance.showQuote"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Weather line",
            subtitle: "Temperature and conditions, Pixel-style ambient line",
            keywords: "glance weather temperature conditions ambient line",
            controlType: "toggle",
            iconName: "partly_cloudy_day",
            configKey: "backgroundWidgets.atAGlance.showWeather"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Now Playing",
            subtitle: "Swap to song title and artist while media plays",
            keywords: "glance media now playing song artist music",
            controlType: "toggle",
            iconName: "music_note",
            configKey: "backgroundWidgets.atAGlance.showMedia"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Alignment",
            subtitle: "Horizontal alignment of the text stack",
            keywords: "glance alignment left center right text",
            controlType: "option",
            iconName: "format_align_left",
            configKey: "backgroundWidgets.atAGlance.alignment",
            options: ["left", "center", "right"]
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Base size",
            subtitle: "Pixel size of the date line; greeting and content scale off it",
            keywords: "glance size font pixel date line",
            controlType: "slider",
            iconName: "format_size",
            configKey: "backgroundWidgets.atAGlance.fontSize",
            from: 12,
            to: 60,
            unit: " px",
            defaultValue: 24
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Max line width",
            subtitle: "Fixed width of the text stack; longer lines elide cleanly",
            keywords: "glance max width line elide truncate text stack",
            controlType: "slider",
            iconName: "width",
            configKey: "backgroundWidgets.atAGlance.maxWidth",
            from: 200,
            to: 900,
            unit: " px",
            defaultValue: 440
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Greeting color",
            subtitle: "Matugen role for the greeting line",
            keywords: "glance greeting color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.atAGlance.greetingColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Date color",
            subtitle: "Matugen role for the date line",
            keywords: "glance date color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.atAGlance.dateColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/at-a-glance",
            section: "AT A GLANCE",
            title: "Content color",
            subtitle: "Matugen role for the quote and battery line",
            keywords: "glance content quote battery color role palette",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.atAGlance.contentColor",
            optionsFrom: "singleRoles"
        },
        {
            route: "widgets/calendar",
            section: "CALENDAR",
            title: "Calendar 1×1",
            subtitle: "Show the 1×1 calendar on the desktop",
            keywords: "calendar 1x1 1×1 enabled desktop widget",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.calendar.v1x1.enabled"
        },
        {
            route: "widgets/calendar",
            section: "CALENDAR",
            title: "Calendar 1×2",
            subtitle: "Show the 1×2 calendar on the desktop",
            keywords: "calendar 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.calendar.v1x2.enabled"
        },
        {
            route: "widgets/calendar",
            section: "CALENDAR",
            title: "Calendar 2×2",
            subtitle: "Show the 2×2 calendar on the desktop",
            keywords: "calendar 2x2 2×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.calendar.v2x2.enabled"
        },
        {
            route: "widgets/calendar",
            section: "CALENDAR",
            title: "Calendar 2×3",
            subtitle: "Show the 2×3 calendar on the desktop",
            keywords: "calendar 2x3 2×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "calendar_today",
            configKey: "backgroundWidgets.calendar.v2x3.enabled"
        },
        {
            route: "widgets/calendar",
            section: "CALENDAR",
            title: "Calendar preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "calendar style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.calendar.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/todo",
            section: "TODO CHECKLIST",
            title: "Todo Checklist 1×1",
            subtitle: "Show the 1×1 todo checklist on the desktop",
            keywords: "todo checklist 1x1 1×1 enabled desktop widget",
            controlType: "toggle",
            iconName: "checklist",
            configKey: "backgroundWidgets.todo.v1x1.enabled"
        },
        {
            route: "widgets/todo",
            section: "TODO CHECKLIST",
            title: "Todo Checklist 1×2",
            subtitle: "Show the 1×2 todo checklist on the desktop",
            keywords: "todo checklist 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "checklist",
            configKey: "backgroundWidgets.todo.v1x2.enabled"
        },
        {
            route: "widgets/todo",
            section: "TODO CHECKLIST",
            title: "Todo Checklist 2×2",
            subtitle: "Show the 2×2 todo checklist on the desktop",
            keywords: "todo checklist 2x2 2×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "checklist",
            configKey: "backgroundWidgets.todo.v2x2.enabled"
        },
        {
            route: "widgets/todo",
            section: "TODO CHECKLIST",
            title: "Todo Checklist 2×3",
            subtitle: "Show the 2×3 todo checklist on the desktop",
            keywords: "todo checklist 2x3 2×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "checklist",
            configKey: "backgroundWidgets.todo.v2x3.enabled"
        },
        {
            route: "widgets/todo",
            section: "TODO CHECKLIST",
            title: "Todo preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "todo style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.todo.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/notes",
            section: "STICKY NOTES",
            title: "Sticky Notes 1×1",
            subtitle: "Show the 1×1 sticky notes on the desktop",
            keywords: "sticky notes 1x1 1×1 enabled desktop widget",
            controlType: "toggle",
            iconName: "description",
            configKey: "backgroundWidgets.notes.v1x1.enabled"
        },
        {
            route: "widgets/notes",
            section: "STICKY NOTES",
            title: "Sticky Notes 1×2",
            subtitle: "Show the 1×2 sticky notes on the desktop",
            keywords: "sticky notes 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "description",
            configKey: "backgroundWidgets.notes.v1x2.enabled"
        },
        {
            route: "widgets/notes",
            section: "STICKY NOTES",
            title: "Sticky Notes 2×2",
            subtitle: "Show the 2×2 sticky notes on the desktop",
            keywords: "sticky notes 2x2 2×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "description",
            configKey: "backgroundWidgets.notes.v2x2.enabled"
        },
        {
            route: "widgets/notes",
            section: "STICKY NOTES",
            title: "Notes preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "notes style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.notes.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/timers",
            section: "PRODUCTIVITY TIMERS",
            title: "Productivity timers",
            subtitle: "Pomodoro, stopwatch and countdown cards",
            keywords: "timers pomodoro stopwatch countdown enabled alarm",
            controlType: "toggle",
            iconName: "timer",
            configKey: "backgroundWidgets.timers.enabled"
        },
        {
            route: "widgets/timers",
            section: "PRODUCTIVITY TIMERS",
            title: "Timers preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "timers style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.timers.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/timers",
            section: "PRODUCTIVITY TIMERS",
            title: "Vertical layout",
            subtitle: "Stack the three timer cards instead of a row",
            keywords: "timers vertical stack row layout",
            controlType: "toggle",
            iconName: "view_column",
            configKey: "backgroundWidgets.timers.vertical"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "System resources",
            subtitle: "Hardware usage and stat cards",
            keywords: "resources enabled hardware stats monitor",
            controlType: "toggle",
            iconName: "memory",
            configKey: "backgroundWidgets.resources.enabled"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Free positioning",
            subtitle: "Drag and position each resource card freely across the desktop",
            keywords: "resources free positioning drag cards",
            controlType: "toggle",
            iconName: "dashboard_customize",
            configKey: "backgroundWidgets.resources.freePositioning"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Vertical layout",
            subtitle: "Stack stat cards vertically instead of in a row",
            keywords: "resources vertical stack row layout",
            controlType: "toggle",
            iconName: "view_column",
            configKey: "backgroundWidgets.resources.vertical"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Fill style",
            subtitle: "Animated wave, smooth linear level, or morphing M3 shape",
            keywords: "resources fill wave linear shape animated",
            controlType: "option",
            iconName: "waves",
            configKey: "backgroundWidgets.resources.fillMode",
            options: ["wave", "linear", "shape"]
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Resources preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "resources style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.resources.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Processor (CPU)",
            subtitle: "CPU load percentage and core temperature",
            keywords: "resources cpu processor load temperature show",
            controlType: "toggle",
            iconName: "memory",
            configKey: "backgroundWidgets.resources.showCpu"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Memory (RAM)",
            subtitle: "Memory usage and used/total gigabytes",
            keywords: "resources ram memory usage gigabytes show",
            controlType: "toggle",
            iconName: "memory_alt",
            configKey: "backgroundWidgets.resources.showRam"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Graphics (GPU)",
            subtitle: "GPU utilization and temperature",
            keywords: "resources gpu graphics utilization temperature show",
            controlType: "toggle",
            iconName: "developer_board",
            configKey: "backgroundWidgets.resources.showGpu"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Storage (Disk)",
            subtitle: "Primary disk utilization and capacity",
            keywords: "resources disk storage utilization capacity show",
            controlType: "toggle",
            iconName: "storage",
            configKey: "backgroundWidgets.resources.showDisk"
        },
        {
            route: "widgets/resources",
            section: "SYSTEM RESOURCES",
            title: "Battery",
            subtitle: "Laptop battery percentage and charging state",
            keywords: "resources battery percentage charging laptop show",
            controlType: "toggle",
            iconName: "battery_charging_full",
            configKey: "backgroundWidgets.resources.showBattery"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Expressive resources",
            subtitle: "Floating M3 shape hardware usage gauges",
            keywords: "expressive resources enabled shapes floating hardware monitor",
            controlType: "toggle",
            iconName: "shapes",
            configKey: "backgroundWidgets.expressiveResources.enabled"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Free positioning",
            subtitle: "Drag and position each shape gauge freely across the desktop",
            keywords: "expressive resources free positioning drag shapes",
            controlType: "toggle",
            iconName: "dashboard_customize",
            configKey: "backgroundWidgets.expressiveResources.freePositioning"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Vertical layout",
            subtitle: "Stack shape gauges vertically instead of in a row",
            keywords: "expressive resources vertical stack row layout",
            controlType: "toggle",
            iconName: "view_column",
            configKey: "backgroundWidgets.expressiveResources.vertical"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Fill style",
            subtitle: "Animated liquid wave or flat level fill",
            keywords: "expressive resources fill wave flat animated",
            controlType: "option",
            iconName: "waves",
            configKey: "backgroundWidgets.expressiveResources.fillMode",
            options: ["wave", "flat"]
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Expressive resources preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "expressive resources style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.expressiveResources.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Processor (CPU)",
            subtitle: "CPU load percentage and core temperature",
            keywords: "expressive resources cpu processor load temperature show",
            controlType: "toggle",
            iconName: "memory",
            configKey: "backgroundWidgets.expressiveResources.showCpu"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Memory (RAM)",
            subtitle: "Memory usage percentage",
            keywords: "expressive resources ram memory usage show",
            controlType: "toggle",
            iconName: "memory_alt",
            configKey: "backgroundWidgets.expressiveResources.showRam"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Graphics (GPU)",
            subtitle: "GPU utilization and temperature",
            keywords: "expressive resources gpu graphics utilization temperature show",
            controlType: "toggle",
            iconName: "developer_board",
            configKey: "backgroundWidgets.expressiveResources.showGpu"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Storage (Disk)",
            subtitle: "Primary disk utilization",
            keywords: "expressive resources disk storage utilization show",
            controlType: "toggle",
            iconName: "storage",
            configKey: "backgroundWidgets.expressiveResources.showDisk"
        },
        {
            route: "widgets/expressive-resources",
            section: "EXPRESSIVE RESOURCES",
            title: "Battery",
            subtitle: "Laptop battery percentage and charging state",
            keywords: "expressive resources battery percentage charging laptop show",
            controlType: "toggle",
            iconName: "battery_charging_full",
            configKey: "backgroundWidgets.expressiveResources.showBattery"
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Media Player 1×1",
            subtitle: "Show the 1×1 media player on the desktop",
            keywords: "media player 1x1 1×1 enabled desktop widget",
            controlType: "toggle",
            iconName: "music_note",
            configKey: "backgroundWidgets.media.v1x1.enabled"
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Media Player 1×2",
            subtitle: "Show the 1×2 media player on the desktop",
            keywords: "media player 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "music_note",
            configKey: "backgroundWidgets.media.v1x2.enabled"
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Media Player 2×2",
            subtitle: "Show the 2×2 media player on the desktop",
            keywords: "media player 2x2 2×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "music_note",
            configKey: "backgroundWidgets.media.v2x2.enabled"
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Media Player 1×3",
            subtitle: "Show the 1×3 media player on the desktop",
            keywords: "media player 1x3 1×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "music_note",
            configKey: "backgroundWidgets.media.v1x3.enabled"
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Media preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "media style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.media.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/media",
            section: "MEDIA PLAYER",
            title: "Background",
            subtitle: "Blur album art thumbnail or desktop wallpaper",
            keywords: "media background blur album art wallpaper",
            controlType: "option",
            iconName: "wallpaper",
            configKey: "backgroundWidgets.media.backgroundMode",
            options: ["art", "wallpaper"]
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Audio visualiser",
            subtitle: "Background audio spectrum bars driven by CAVA",
            keywords: "visualiser visualizer enabled cava spectrum bars desktop",
            controlType: "toggle",
            iconName: "graphic_eq",
            configKey: "visualiser.enabled"
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Auto-hide dock",
            subtitle: "Hide the dock while the visualiser is active",
            keywords: "visualiser autohide dock hide active",
            controlType: "toggle",
            iconName: "layers_clear",
            configKey: "visualiser.autoHideDock"
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Position",
            subtitle: "Screen edge the visualiser grows from",
            keywords: "visualiser position top left bottom right edge",
            controlType: "option",
            iconName: "vertical_align_center",
            configKey: "visualiser.position",
            options: ["top", "left", "bottom", "right"]
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Style",
            subtitle: "Wave, bars or ambient edge glow",
            keywords: "visualiser style wave bars glow frequency",
            controlType: "option",
            iconName: "cadence",
            configKey: "visualiser.style",
            options: ["wave", "wave_outlined", "bars", "glow"]
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Corner rounding",
            subtitle: "Rounding of bar inner corners",
            keywords: "visualiser corner rounding bars",
            controlType: "stepper",
            iconName: "rounded_corner",
            configKey: "visualiser.rounding",
            defaultValue: 6,
            from: 0,
            to: 24,
            step: 1,
            suffix: " px"
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Bar spacing",
            subtitle: "Gap between individual frequency bars",
            keywords: "visualiser bar spacing gap frequency",
            controlType: "stepper",
            iconName: "space_bar",
            configKey: "visualiser.spacing",
            defaultValue: 4,
            from: 0,
            to: 20,
            step: 1,
            suffix: " px"
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Color palette",
            subtitle: "Theme color palette for the visualiser",
            keywords: "visualiser color palette gradient role theme",
            controlType: "option",
            iconName: "palette",
            configKey: "visualiser.color",
            optionsFrom: "pairRoles"
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Frame rate",
            subtitle: "Higher is smoother and costs more CPU",
            keywords: "visualiser frame rate fps smooth cpu",
            controlType: "option",
            iconName: "speed",
            configKey: "visualiser.fps",
            options: [15, 30, 60, 90, 120]
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Frequency bars",
            subtitle: "Number of FFT bars sent by cava",
            keywords: "visualiser bars count fft cava frequency",
            controlType: "stepper",
            iconName: "bar_chart",
            configKey: "visualiser.bars",
            from: 20,
            to: 120,
            step: 10
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Gain",
            subtitle: "Amplitude gain of the visualiser",
            keywords: "visualiser gain amplitude",
            controlType: "stepper",
            iconName: "bar_chart",
            configKey: "visualiser.gain",
            defaultValue: 0.5,
            from: 0,
            to: 2,
            step: 0.1
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Glow brightness",
            subtitle: "Output brightness of the ambient glow",
            keywords: "visualiser glow brightness",
            controlType: "stepper",
            iconName: "brightness_6",
            configKey: "visualiser.brightness",
            defaultValue: 1.0,
            from: 0,
            to: 2,
            step: 0.1
        },
        {
            route: "widgets/visualiser",
            section: "AUDIO VISUALISER",
            title: "Input device",
            subtitle: "Audio source for the visualiser",
            keywords: "visualiser input device audio source sink",
            controlType: "nav"
        },
        {
            route: "widgets/images",
            section: "CUSTOM IMAGES",
            title: "Custom images on desktop",
            subtitle: "Display pinned photos on your desktop wallpaper",
            keywords: "images photos pinned desktop enabled custom",
            controlType: "toggle",
            iconName: "visibility",
            configKey: "backgroundWidgets.customImage.enabled"
        },
        {
            route: "widgets/custom-text",
            section: "CUSTOM TEXT",
            title: "Custom text",
            subtitle: "Free text on the desktop, edited here",
            keywords: "custom text free desktop enabled",
            controlType: "toggle",
            iconName: "text_fields",
            configKey: "backgroundWidgets.customText.enabled"
        },
        {
            route: "widgets/custom-text",
            section: "CUSTOM TEXT",
            title: "Text content",
            subtitle: "Free text shown on the desktop",
            keywords: "custom text content edit words",
            controlType: "nav"
        },
        {
            route: "widgets/custom-text",
            section: "CUSTOM TEXT",
            title: "Font size",
            subtitle: "Pixel size of the free text",
            keywords: "custom text font size pixel",
            controlType: "stepper",
            iconName: "format_size",
            configKey: "backgroundWidgets.customText.fontSize",
            from: 12,
            to: 160,
            step: 2,
            suffix: " px"
        },
        {
            route: "widgets/custom-text",
            section: "CUSTOM TEXT",
            title: "Font style",
            subtitle: "Regular, bold, thin, slanted, or smooth typography",
            keywords: "custom text font style bold thin slanted smooth",
            controlType: "option",
            iconName: "font_download",
            configKey: "backgroundWidgets.customText.fontStyle",
            options: ["regular", "bold", "thin", "slanted", "smooth"]
        },
        {
            route: "widgets/custom-text",
            section: "CUSTOM TEXT",
            title: "Alignment",
            subtitle: "Text alignment inside the widget",
            keywords: "custom text alignment left center right",
            controlType: "option",
            iconName: "format_align_left",
            configKey: "backgroundWidgets.customText.alignment",
            options: ["left", "center", "right"]
        },
        {
            route: "widgets/user-card",
            section: "USER CARD",
            title: "User Card 1×2",
            subtitle: "Show the 1×2 user card on the desktop",
            keywords: "user card 1x2 1×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "person",
            configKey: "backgroundWidgets.usercard.v1x2.enabled"
        },
        {
            route: "widgets/user-card",
            section: "USER CARD",
            title: "User Card 2×2",
            subtitle: "Show the 2×2 user card on the desktop",
            keywords: "user card 2x2 2×2 enabled desktop widget",
            controlType: "toggle",
            iconName: "person",
            configKey: "backgroundWidgets.usercard.v2x2.enabled"
        },
        {
            route: "widgets/user-card",
            section: "USER CARD",
            title: "User Card 2×3",
            subtitle: "Show the 2×3 user card on the desktop",
            keywords: "user card 2x3 2×3 enabled desktop widget",
            controlType: "toggle",
            iconName: "person",
            configKey: "backgroundWidgets.usercard.v2x3.enabled"
        },
        {
            route: "widgets/user-card",
            section: "USER CARD",
            title: "User card preset",
            subtitle: "Wallpaper, frosted Blur, or solid Material surface",
            keywords: "user card style preset wallpaper material blur",
            controlType: "option",
            iconName: "category",
            configKey: "backgroundWidgets.usercard.style",
            options: ["wallpaper", "material", "blur"]
        },
        {
            route: "widgets/stickers",
            section: "STICKERS",
            title: "Stickers on desktop",
            subtitle: "Display stickers on your desktop wallpaper",
            keywords: "stickers desktop enabled pin pictures",
            controlType: "toggle",
            iconName: "visibility",
            configKey: "backgroundWidgets.sticker.enabled"
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Lyrics widget",
            subtitle: "Desktop synced lyrics with playback follow and karaoke sweep",
            keywords: "lyrics enabled synced karaoke sweep desktop",
            controlType: "toggle",
            iconName: "lyrics",
            configKey: "backgroundWidgets.lyrics.enabled"
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Widget size",
            subtitle: "Vertical lyrics display height (Small, Medium [default], Large)",
            keywords: "lyrics size height small medium large",
            controlType: "option",
            iconName: "format_line_spacing",
            configKey: "backgroundWidgets.lyrics.size",
            options: ["small", "medium", "large"]
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Font size",
            subtitle: "Native font pixel size for crisp, unscaled lyrics text",
            keywords: "lyrics font size pixel crisp native",
            controlType: "slider",
            iconName: "format_size",
            configKey: "backgroundWidgets.lyrics.fontSize",
            from: 14,
            to: 32,
            step: 1,
            unit: " px",
            defaultValue: 20
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Background card",
            subtitle: "Show background backdrop behind lyrics or float transparently",
            keywords: "lyrics background backdrop card show",
            controlType: "toggle",
            iconName: "wallpaper",
            configKey: "backgroundWidgets.lyrics.showBackground"
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Background style",
            subtitle: "Solid card with accent shapes, blurred album art, wallpaper blur, or subtle shadow scrim",
            keywords: "lyrics background style default solid card art blur shadow scrim",
            controlType: "option",
            iconName: "palette",
            configKey: "backgroundWidgets.lyrics.backgroundType",
            options: ["default", "art", "blur", "shadow"]
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Text alignment",
            subtitle: "Align lyrics to middle, left, or right",
            keywords: "lyrics alignment left center right text",
            controlType: "option",
            iconName: "format_align_center",
            configKey: "backgroundWidgets.lyrics.alignment",
            options: ["left", "center", "right"]
        },
        {
            route: "widgets/category",
            section: "LYRICS WIDGET",
            title: "Invert colors",
            subtitle: "Invert lyrics colors for better contrast on light wallpapers",
            keywords: "lyrics invert colors contrast light",
            controlType: "toggle",
            iconName: "invert_colors",
            configKey: "backgroundWidgets.lyrics.invertColors"
        }
    ]
}

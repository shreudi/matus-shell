pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Weather card widget with 1x1/1x2/1x3/2x3 layouts and Material/Wallpaper/Blur styles
BackgroundWidgetRoot {
    id: root

    property string sizeMode: "1x3"

    readonly property var wx: MatusWeatherService

    // Hero condition panel (1x2 slab)
    readonly property color heroPanelFill: root.isMaterial ? root.accentColor : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.18) : Theming.withAlpha(Theming.shadow, 0.30))

    readonly property color heroPanelOn: root.isMaterial ? root.accentColorOn : root.accentColor

    // Capsule badges & chips
    readonly property color badgeFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.10) : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(Theming.surfaceOn, 0.18) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.75))

    readonly property color dividerColor: root.surfaceDivider

    // 2x3 Metric tiles
    readonly property color tileNormalFill: root.surfaceCardFill

    readonly property color tileHighlightFill: root.isMaterial ? Theming.withAlpha(root.accentColor, 0.25) : ((root.isBlur || root.isLiquid) ? Theming.withAlpha(root.accentColor, 0.15) : Theming.withAlpha(root.accentColor, 0.12))

    readonly property color tileHighlightBorder: root.showBorders ? Theming.withAlpha(root.accentColor, 0.45) : "transparent"

    readonly property real tileHighlightBorderWidth: root.cardBorderWidth

    readonly property real cardSpacing: root.cellSpacing

    readonly property real singleWidth: root.cellWidth

    readonly property real cardHeight: root.cellHeight

    readonly property real doubleHeight: root.cellHeight2

    readonly property real cornerRadius: 26

    readonly property real snapWidth1: root.singleWidth

    readonly property real snapWidth2: root.cellWidth2

    readonly property real snapWidth3: root.cellWidth3

    readonly property bool isExpanded: root.sizeMode === "2x3"

    style: MatusConfig.backgroundWidgets.weather.card.style || "material"
    styleConfig: MatusConfig.backgroundWidgets.weather.card
    backgroundColorRole: MatusConfig.backgroundWidgets.weather.card.backgroundColor
    implicitWidth: root.snapWidth3
    implicitHeight: root.cardHeight
    width: implicitWidth
    height: implicitHeight
    state: root.sizeMode

    states: [
        State {
            name: "1x1"

            PropertyChanges {
                target: root
                implicitWidth: root.snapWidth1
                implicitHeight: root.cardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByOneContent
            }
        },
        State {
            name: "1x2"

            PropertyChanges {
                target: root
                implicitWidth: root.snapWidth2
                implicitHeight: root.cardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByTwoContent
            }
        },
        State {
            name: "1x3"

            PropertyChanges {
                target: root
                implicitWidth: root.snapWidth3
                implicitHeight: root.cardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByThreeContent
            }
        },
        State {
            name: "2x3"

            PropertyChanges {
                target: root
                implicitWidth: root.snapWidth3
                implicitHeight: root.doubleHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: twoByThreeContent
            }
        }
    ]

    Behavior on implicitWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on implicitHeight {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Shared backdrop (material, wallpaper, or blur)
    BackgroundWidgetBackdrop {
        anchors.fill: parent
        widgetRoot: root
        radius: root.cornerRadius
    }

    // Shared size-mode content, driven by root.state and tinted by style tokens
    Loader {
        id: contentLoader

        anchors.fill: parent
        sourceComponent: oneByThreeContent
    }

    // 1x1 compact tile
    Component {
        id: oneByOneContent

        Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 0

                // Top Condition Badge Row
                RowLayout {
                    Layout.fillWidth: true

                    WeatherCookieIcon {
                        Layout.preferredWidth: implicitWidth
                        Layout.preferredHeight: implicitHeight
                        implicitWidth: 34
                        implicitHeight: 34
                        glyphSize: 18
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Feels like micro badge
                    Rectangle {
                        visible: root.wx.feelsLike !== ""
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: feelsText1x1.implicitWidth + 10
                        implicitHeight: Layout.preferredHeight
                        implicitWidth: Layout.preferredWidth
                        radius: height / 2
                        color: root.badgeFill
                        border.width: root.cardBorderWidth
                        border.color: root.cardBorderColor

                        MatusText {
                            id: feelsText1x1

                            anchors.centerIn: parent
                            text: root.wx.feelsLike
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Medium
                            color: root.onSurface
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Prominent Temperature
                MatusText {
                    text: root.wx.temperature
                    size: 34
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                }

                // Condition / Location subtitle
                MatusText {
                    Layout.fillWidth: true
                    text: root.wx.description || root.wx.location
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    opacity: root.dimOpacity
                    elide: Text.ElideRight
                    color: root.onSurface
                }
            }
        }
    }

    // 1x2 horizontal glance
    Component {
        id: oneByTwoContent

        Item {
            anchors.fill: parent

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Condition panel — hero slab clipped to square off the inner right edge
                Item {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 112
                    clip: true

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width + root.cornerRadius * 2
                        height: parent.height
                        radius: root.cornerRadius
                        color: root.heroPanelFill
                    }

                    // Hairline separation when widget borders are enabled
                    Rectangle {
                        visible: root.cardBorderWidth > 0
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: root.cardBorderColor
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        MatusIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.wx.iconName
                            fill: 1
                            color: root.heroPanelOn
                            font.pixelSize: 38
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.wx.temperature
                            opacity: 0.8
                            color: root.heroPanelOn
                            size: Theming.fontSizeNormal
                            weight: MatusText.Weight.DemiBold
                        }
                    }
                }

                // Right metadata & metrics column
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 14
                    Layout.leftMargin: 12
                    spacing: 4

                    MatusText {
                        Layout.fillWidth: true
                        text: root.wx.location || "Weather"
                        elide: Text.ElideRight
                        color: root.onSurface
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.DemiBold
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.wx.description || root.wx.location || "Weather"
                        opacity: root.dimOpacity
                        elide: Text.ElideRight
                        color: root.onSurface
                        size: Theming.fontSizeSmall
                    }

                    Item {
                        Layout.fillHeight: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        WeatherMetricChip {
                            icon: "humidity_mid"
                            value: root.wx.humidity
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 10
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            color: root.dividerColor
                        }

                        WeatherMetricChip {
                            icon: "air"
                            value: root.wx.windSpeed
                        }
                    }
                }
            }
        }
    }

    // 1x3 wide panoramic glance
    Component {
        id: oneByThreeContent

        Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                WeatherWideHeader {}

                Item {
                    Layout.fillHeight: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 5
                    spacing: 16

                    WeatherMetricChip {
                        icon: "humidity_mid"
                        value: root.wx.humidity
                    }

                    WeatherMetricChip {
                        icon: "cloud"
                        value: root.wx.cloudCover
                    }

                    WeatherMetricChip {
                        icon: "air"
                        value: root.wx.windSpeed
                    }

                    WeatherMetricChip {
                        icon: "speed"
                        value: root.wx.pressure
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ColumnLayout {
                        visible: root.wx.sunrise !== "" && root.wx.sunset !== ""
                        Layout.topMargin: -4
                        Layout.rightMargin: 5
                        spacing: 2

                        WeatherMetricChip {
                            icon: "wb_twilight"
                            value: root.wx.sunrise
                        }

                        WeatherMetricChip {
                            icon: "nights_stay"
                            value: root.wx.sunset
                        }
                    }
                }
            }
        }
    }

    // 2x3 expanded metric grid
    Component {
        id: twoByThreeContent

        Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                WeatherWideHeader {}

                // Fading horizontal divider
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 2

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width - 48
                        height: 1
                        opacity: 0.15
                        gradient: Gradient {
                            orientation: Gradient.Horizontal

                            GradientStop {
                                position: 0.0
                                color: "transparent"
                            }
                            GradientStop {
                                position: 0.2
                                color: root.onSurface
                            }
                            GradientStop {
                                position: 0.8
                                color: root.onSurface
                            }
                            GradientStop {
                                position: 1.0
                                color: "transparent"
                            }
                        }
                    }
                }

                // 3x2 Grid of elevated metric tiles
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    WeatherMetricTile {
                        icon: "humidity_mid"
                        value: root.wx.humidity
                        label: "Humidity"
                        highlighted: true
                    }

                    WeatherMetricTile {
                        icon: "air"
                        value: root.wx.windSpeed
                        label: "Wind"
                    }

                    WeatherMetricTile {
                        icon: "cloud"
                        value: root.wx.cloudCover
                        label: "Cloud cover"
                        highlighted: true
                    }

                    WeatherMetricTile {
                        icon: "thermostat"
                        value: root.wx.feelsLike
                        label: "Feels like"
                    }

                    WeatherMetricTile {
                        icon: "rainy"
                        value: root.wx.precipitation
                        label: "Precipitation"
                        highlighted: true
                    }

                    WeatherMetricTile {
                        icon: "speed"
                        value: root.wx.pressure
                        label: "Pressure"
                    }
                }
            }
        }
    }

    // Condition cookie icon with M3 12-sided organic shape
    component WeatherCookieIcon: MaterialShape {
        id: cookie

        property real glyphSize: 24

        implicitWidth: 48
        implicitHeight: 48
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        shape: MaterialShape.Shape.Cookie12Sided
        color: root.accentColor

        MatusIcon {
            anchors.centerIn: parent
            text: root.wx.iconName
            fill: 1
            color: root.accentColorOn
            font.pixelSize: cookie.glyphSize
        }
    }

    // Metric chip: compact icon + value readout (normal for 1x2, large for 1x3)
    component WeatherMetricChip: Row {
        id: chip

        property string icon
        property string value
        property bool large: false

        spacing: 4

        MatusIcon {
            id: chipIcon

            anchors.verticalCenter: parent.verticalCenter
            text: chip.icon
            color: root.onSurface
            opacity: root.dimOpacity
            font.pixelSize: 14
        }

        MatusText {
            id: chipText

            anchors.verticalCenter: parent.verticalCenter
            text: chip.value || "--"
            color: root.onSurface
            opacity: root.dimOpacity
            size: Theming.fontSizeSmallie
            weight: MatusText.Weight.Medium
        }
    }

    // Metric tile for the expanded 2x3 grid
    component WeatherMetricTile: Rectangle {
        id: tile

        property string icon
        property string value
        property string label
        property bool highlighted: false

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 18
        color: root.tileNormalFill
        border.width: root.cardBorderWidth
        border.color: root.cardBorderColor
        state: tile.highlighted ? "highlighted" : "normal"

        states: [
            State {
                name: "normal"

                PropertyChanges {
                    target: tile
                    color: root.tileNormalFill
                    border.width: root.cardBorderWidth
                    border.color: root.cardBorderColor
                }

                PropertyChanges {
                    target: tileIcon
                    color: root.onSurface
                }
            },
            State {
                name: "highlighted"

                PropertyChanges {
                    target: tile
                    color: root.tileHighlightFill
                    border.width: root.tileHighlightBorderWidth
                    border.color: root.tileHighlightBorder
                }

                PropertyChanges {
                    target: tileIcon
                    color: root.accentColor
                }
            }
        ]

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 3

            MatusIcon {
                id: tileIcon

                Layout.alignment: Qt.AlignHCenter
                text: tile.icon
                color: root.onSurface
                font.pixelSize: 20
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                text: tile.value || "--"
                color: root.onSurface
                size: Theming.fontSizeSmallie
                weight: MatusText.Weight.DemiBold
            }

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                text: tile.label
                opacity: root.dimOpacity
                color: root.onSurface
                size: Theming.fontSizeSmaller
                weight: MatusText.Weight.Medium
            }
        }
    }

    // Wide header shared by 1x3 and 2x3
    component WeatherWideHeader: RowLayout {
        Layout.fillWidth: true
        spacing: 12

        MatusText {
            Layout.alignment: Qt.AlignTop
            text: root.wx.temperature
            color: root.accentColor
            size: 38
            weight: MatusText.Weight.DemiBold
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            spacing: -2

            MatusText {
                Layout.fillWidth: true
                text: root.wx.description || "Weather"
                elide: Text.ElideRight
                color: root.onSurface
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.DemiBold
            }

            MatusText {
                Layout.fillWidth: true
                text: root.wx.location
                opacity: root.dimOpacity
                elide: Text.ElideRight
                color: root.onSurface
                size: Theming.fontSizeSmallie
            }
        }

        WeatherCookieIcon {
            Layout.topMargin: -4
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            implicitWidth: 48
            implicitHeight: 48
            glyphSize: 24
        }
    }
}

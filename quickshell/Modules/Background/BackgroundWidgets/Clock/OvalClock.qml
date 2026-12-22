pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Circular clock widget with pill time band, weekday above, and date below (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property string style: MatusConfig.backgroundWidgets.clock.oval.style || "material"
    property bool showDate: MatusConfig.backgroundWidgets.clock.oval.showDate
    property bool showSeconds: MatusConfig.backgroundWidgets.clock.oval.showSeconds
    property string backgroundColorRole: MatusConfig.backgroundWidgets.clock.oval.backgroundColor
    property string accentColorRole: MatusConfig.backgroundWidgets.clock.oval.accentColor

    readonly property real baseSize: 220
    readonly property bool isGlass: root.style === "glass"
    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property date now: clock.date
    readonly property string timeText: {
        const h = root.now.getHours()
        const hh = root.is12Hour ? String(h % 12 === 0 ? 12 : h % 12) : String(h).padStart(2, "0")
        return hh + ":" + String(root.now.getMinutes()).padStart(2, "0")
    }
    readonly property string dayText: root.now.toLocaleDateString(Qt.locale(), "dddd")
    readonly property string dateText: root.now.toLocaleDateString(Qt.locale(), "d MMMM")
    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl
    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color onSurface: root.isMaterial ? Theming.roleOnColor(root.backgroundColorRole) : Theming.surfaceOn
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)
    readonly property color accentOnColor: Theming.roleOnColor(root.accentColorRole)

    widgetScale: MatusConfig.backgroundWidgets.clock.oval.scale ?? 1.0
    marginBaseX: root.baseSize
    marginBaseY: root.baseSize

    implicitWidth: root.baseSize
    implicitHeight: root.baseSize
    width: implicitWidth
    height: implicitHeight

    SystemClock {
        id: clock

        precision: root.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Circular backdrop matched to Weather/Sun widget styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : (root.isGlass ? glassBackdrop : null))
    }

    // Supersampled pill band and labels
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            id: stage

            readonly property real diameter: Math.min(stage.width, stage.height)

            anchors.fill: parent

            // Center pill holding the time
            Rectangle {
                id: band

                anchors.centerIn: parent
                width: Math.round(stage.diameter * 0.84)
                height: Math.round(stage.diameter * 0.38)
                radius: height / 2
                color: root.accentColor

                MatusText {
                    anchors.centerIn: parent
                    size: Math.round(stage.diameter * 0.20)
                    color: root.accentOnColor
                    text: root.timeText
                    axes: ({
                            "wght": 640,
                            "wdth": 100,
                            "ROND": 100
                        })
                    font.features: ({
                            "tnum": 1
                        })
                }
            }

            // Weekday above the pill
            MatusText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: band.top
                anchors.bottomMargin: Math.round(stage.diameter * 0.05)
                size: Math.round(15 * root.renderScale)
                weight: MatusText.Weight.DemiBold
                color: root.onSurface
                text: root.dayText
            }

            // Date below the pill
            MatusText {
                visible: root.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: band.bottom
                anchors.topMargin: Math.round(stage.diameter * 0.05)
                size: Math.round(15 * root.renderScale)
                weight: MatusText.Weight.DemiBold
                color: root.onSurface
                text: root.dateText
            }

            // Orbiting seconds dot
            Rectangle {
                readonly property real angle: root.now.getSeconds() / 60 * 2 * Math.PI
                readonly property real orbitRadius: stage.diameter / 2 - 10 * root.renderScale

                visible: root.showSeconds
                x: stage.width / 2 + Math.sin(angle) * orbitRadius - width / 2
                y: stage.height / 2 - Math.cos(angle) * orbitRadius - height / 2
                width: 8 * root.renderScale
                height: 8 * root.renderScale
                radius: width / 2
                color: root.accentColor
            }
        }
    }

    Component {
        id: materialBackdrop

        MaterialShape {
            anchors.fill: parent
            shape: MaterialShape.Shape.Circle
            color: root.bgColor
        }
    }

    Component {
        id: blurBackdrop

        MatusDitherBlur {
            anchors.fill: parent
            cornerRadius: root.baseSize / 2
            canvasX: root.visualCanvasX
            canvasY: root.visualCanvasY
            screenWidth: root.screenWidth
            screenHeight: root.screenHeight
            visualScale: root.effectiveScale
        }
    }

    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.baseSize / 2
            color: Theming.surfaceContainer

            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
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
                radius: root.baseSize / 2
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
            }
        }
    }
}

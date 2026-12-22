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

// Digital time inside an expressive cookie shape card (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property string style: MatusConfig.backgroundWidgets.clock.shape.style || "material"
    property string shapeName: MatusConfig.backgroundWidgets.clock.shape.shape || "Cookie9Sided"
    property bool showDate: MatusConfig.backgroundWidgets.clock.shape.showDate
    property bool showSeconds: MatusConfig.backgroundWidgets.clock.shape.showSeconds
    property string backgroundColorRole: MatusConfig.backgroundWidgets.clock.shape.backgroundColor
    property string accentColorRole: MatusConfig.backgroundWidgets.clock.shape.accentColor

    readonly property real baseSize: 220
    readonly property real cornerRadius: 28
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
    readonly property string dateText: root.now.toLocaleDateString(Qt.locale(), "ddd d MMM")
    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl
    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)
    readonly property color accentOnColor: Theming.roleOnColor(root.accentColorRole)

    widgetScale: MatusConfig.backgroundWidgets.clock.shape.scale ?? 1.0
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

    // Backdrop matched to Weather/Sun widget styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : (root.isGlass ? glassBackdrop : null))
    }

    // Supersampled expressive shape and typography
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            id: stage

            anchors.fill: parent

            MaterialShape {
                anchors.centerIn: parent
                width: Math.min(stage.width, stage.height) - 18 * root.renderScale
                height: width
                shapeString: root.shapeName
                color: root.accentColor
                rotation: root.showSeconds ? root.now.getSeconds() * 6 : 0

                Behavior on rotation {
                    RotationAnimation {
                        duration: MatusMotion.durationLong2
                        direction: RotationAnimation.Clockwise
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveDefaultSpatial
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: -4 * root.renderScale

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Math.round(52 * root.renderScale)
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

                MatusText {
                    visible: root.showDate
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Math.round(14 * root.renderScale)
                    weight: MatusText.Weight.DemiBold
                    color: Theming.withAlpha(root.accentOnColor, 0.80)
                    text: root.dateText
                }
            }
        }
    }

    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: root.bgColor
        }
    }

    Component {
        id: blurBackdrop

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
                radius: root.cornerRadius
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
            }
        }
    }
}

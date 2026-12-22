pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Rounded square card with stacked rounded hour over minute and date (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property string style: MatusConfig.backgroundWidgets.clock.stackedCard.style || "material"
    property bool showDate: MatusConfig.backgroundWidgets.clock.stackedCard.showDate
    property bool showSeconds: MatusConfig.backgroundWidgets.clock.stackedCard.showSeconds
    property string backgroundColorRole: MatusConfig.backgroundWidgets.clock.stackedCard.backgroundColor
    property string accentColorRole: MatusConfig.backgroundWidgets.clock.stackedCard.accentColor

    readonly property real baseSize: 220
    readonly property real cornerRadius: 28
    readonly property bool isGlass: root.style === "glass"
    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property date now: clock.date
    readonly property string hourText: {
        const h = root.now.getHours()
        return root.is12Hour ? String(h % 12 === 0 ? 12 : h % 12) : String(h).padStart(2, "0")
    }
    readonly property string minuteText: String(root.now.getMinutes()).padStart(2, "0")
    readonly property string secondText: String(root.now.getSeconds()).padStart(2, "0")
    readonly property string dateText: root.now.toLocaleDateString(Qt.locale(), "ddd d MMM") + (root.showSeconds ? "  ·  " + root.secondText : "")
    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl
    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color onSurface: root.isMaterial ? Theming.roleOnColor(root.backgroundColorRole) : Theming.surfaceOn
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)

    widgetScale: MatusConfig.backgroundWidgets.clock.stackedCard.scale ?? 1.0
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

    // Card backdrop matched to Weather/Sun widget styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : (root.isGlass ? glassBackdrop : null))
    }

    // Supersampled stacked digits and date
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            id: stage

            readonly property int dateSize: Math.max(Math.round(11 * root.renderScale), Math.round(stage.height * 0.064))
            readonly property int dateBox: root.showDate ? Math.round(stage.dateSize * 1.45) : 0
            readonly property int unit: Math.max(Math.round(24 * root.renderScale), Math.min((stage.height - 54 * root.renderScale - stage.dateBox) / 1.64, (stage.width - 54 * root.renderScale) / 1.35))

            anchors.fill: parent

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round((stage.height - height) / 2) - Math.round(stage.unit * 0.02)
                spacing: Math.round(2 * root.renderScale)

                // Both lines share the wider width so single-digit hours center cleanly over minutes
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(hourLabel.implicitWidth, minuteLabel.implicitWidth)
                    height: Math.round(stage.unit * 1.64)

                    MatusText {
                        id: hourLabel

                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        rightPadding: Math.round(stage.unit * 0.03)
                        y: 0
                        height: Math.round(stage.unit * 0.82)
                        size: stage.unit
                        color: root.onSurface
                        text: root.hourText
                        axes: ({
                                "wght": 620,
                                "wdth": 100,
                                "ROND": 100
                            })
                        font.letterSpacing: -Math.round(stage.unit * 0.03)
                        font.features: ({
                                "tnum": 1
                            })
                    }

                    MatusText {
                        id: minuteLabel

                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        rightPadding: Math.round(stage.unit * 0.03)
                        y: Math.round(stage.unit * 0.82)
                        height: Math.round(stage.unit * 0.82)
                        size: stage.unit
                        color: root.accentColor
                        text: root.minuteText
                        axes: ({
                                "wght": 620,
                                "wdth": 100,
                                "ROND": 100
                            })
                        font.letterSpacing: -Math.round(stage.unit * 0.03)
                        font.features: ({
                                "tnum": 1
                            })
                    }
                }

                MatusText {
                    visible: root.showDate
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: stage.dateSize
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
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

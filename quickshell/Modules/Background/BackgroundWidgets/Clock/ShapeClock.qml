pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Digital time inside an expressive cookie shape card (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property string shapeName: MatusConfig.backgroundWidgets.clock.shape.shape || "Cookie9Sided"
    property bool showDate: MatusConfig.backgroundWidgets.clock.shape.showDate
    property bool showSeconds: MatusConfig.backgroundWidgets.clock.shape.showSeconds

    readonly property real baseSize: 220
    readonly property real cornerRadius: 28
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property date now: clock.date
    readonly property string timeText: {
        const h = root.now.getHours()
        const hh = root.is12Hour ? String(h % 12 === 0 ? 12 : h % 12) : String(h).padStart(2, "0")
        return hh + ":" + String(root.now.getMinutes()).padStart(2, "0")
    }
    readonly property string dateText: root.now.toLocaleDateString(Qt.locale(), "ddd d MMM")

    style: MatusConfig.backgroundWidgets.clock.shape.style || "material"
    backgroundColorRole: MatusConfig.backgroundWidgets.clock.shape.backgroundColor
    accentColorRole: MatusConfig.backgroundWidgets.clock.shape.accentColor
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

    // Backdrop matched to shared widget styles
    BackgroundWidgetBackdrop {
        anchors.fill: parent
        widgetRoot: root
        radius: root.cornerRadius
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
                    color: root.accentColorOn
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
                    color: Theming.withAlpha(root.accentColorOn, 0.80)
                    text: root.dateText
                }
            }
        }
    }
}

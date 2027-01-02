pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import qs.Core
import qs.Components.Shapes
import qs.Modules.Hub

// Miniature CookieClock illustration with dial ticks, hands, and date bubble.
Item {
    id: root

    property var tone: null
    property color colBackground: Theming.withAlpha(effTone.acc, 0.22)
    property color colOnBackground: effTone.on
    property color colHourHand: effTone.acc
    property color colMinuteHand: effTone.on
    property color colSecondHand: effTone.onVariant
    property color colDateContainer: effTone.well
    property color colOnDateContainer: effTone.on
    property bool showDate: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property bool _clockActive: root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)
    readonly property real baseSize: 230
    readonly property int clockHour: clock.date.getHours() % 12
    readonly property int clockMinute: clock.date.getMinutes()
    readonly property int clockSecond: clock.date.getSeconds()
    readonly property string _hourTickPath: _buildTickPath(12, false, 91, 103)
    readonly property string _minTickPath: _buildTickPath(60, true, 98, 103)

    function _buildTickPath(count: int, skipFive: bool, rInner: real, rOuter: real): string {
        const cx = root.baseSize / 2
        const cy = root.baseSize / 2
        const step = (2 * Math.PI) / count
        let d = ""
        for (let i = 0; i < count; i++) {
            if (skipFive && i % 5 === 0)
                continue
            const a = step * i
            const ca = Math.cos(a)
            const sa = Math.sin(a)
            d += "M " + (cx + rInner * ca).toFixed(2) + " " + (cy + rInner * sa).toFixed(2)
            d += " L " + (cx + rOuter * ca).toFixed(2) + " " + (cy + rOuter * sa).toFixed(2) + " "
        }
        return d
    }

    implicitWidth: Math.round(140 * Theming.spacingMultiplier)
    implicitHeight: Math.round(140 * Theming.spacingMultiplier)

    SystemClock {
        id: clock

        enabled: root._clockActive
        precision: SystemClock.Seconds
    }

    Item {
        anchors.centerIn: parent
        width: root.baseSize
        height: root.baseSize
        scale: Math.min(root.width, root.height) / root.baseSize
        transformOrigin: Item.Center

        // Drop shadow behind cookie shape
        MultiEffect {
            anchors.fill: parent
            source: cookieShape
            visible: MatusConfig.appearance.shadows.enabled
            shadowEnabled: MatusConfig.appearance.shadows.enabled
            shadowColor: Theming.withAlpha(root.effTone.bg, 0.3)
            shadowBlur: 0.6
        }

        // Cookie shape background
        MaterialShape {
            id: cookieShape

            anchors.fill: parent
            shapeString: MatusConfig.backgroundWidgets.clock.cookie.shape || "Cookie9Sided"
            color: root.colBackground
        }

        // Dial ticks (12 hour + 48 minute ticks in a single GPU Shape)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: Theming.withAlpha(root.colOnBackground, 0.6)
                strokeWidth: 3
                capStyle: ShapePath.RoundCap

                PathSvg {
                    path: root._hourTickPath
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Theming.withAlpha(root.colOnBackground, 0.3)
                strokeWidth: 1.5
                capStyle: ShapePath.RoundCap

                PathSvg {
                    path: root._minTickPath
                }
            }
        }

        // Date indicator bubble (Pentagon at top-left)
        Item {
            visible: root.showDate
            z: 10
            width: 52
            height: 52
            x: 4
            y: 4

            MaterialShape {
                anchors.fill: parent
                shape: MaterialShape.Shape.Pentagon
                color: root.colDateContainer
            }

            // matus-text-keep: Titan One numeral from CookieClock.qml
            Text {
                anchors.centerIn: parent
                text: Qt.formatDate(clock.date, "d")
                color: root.colOnDateContainer
                font.family: Theming.fontFamilyDisplay
                font.pixelSize: 22
                font.bold: true
                renderType: Text.QtRendering
            }
        }

        // Hour Hand (classic style: framed rounded rectangle)
        Item {
            anchors.fill: parent
            rotation: -90 + (360 / 12) * (root.clockHour + root.clockMinute / 60)

            Behavior on rotation {
                enabled: root._clockActive

                RotationAnimation {
                    direction: RotationAnimation.Clockwise
                    duration: MatusMotion.durationMedium2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveEmphasized
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round(parent.width / 2 - 5)
                width: 74
                height: 10
                radius: 5
                color: root.colHourHand
                border.color: Theming.withAlpha(root.colBackground, 0.8)
                border.width: 2
            }
        }

        // Minute Hand (classic style: flat bar with 15px tail past the pivot)
        Item {
            anchors.fill: parent
            rotation: -90 + (360 / 60) * root.clockMinute

            Behavior on rotation {
                enabled: root._clockActive

                RotationAnimation {
                    direction: RotationAnimation.Clockwise
                    duration: MatusMotion.durationMedium2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveEmphasized
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round(parent.width / 2 - 2.5) - 15
                width: 95
                height: 5
                radius: 2.5
                color: root.colMinuteHand
            }
        }

        // Second Hand (line style)
        Item {
            anchors.fill: parent
            rotation: -90 + (360 / 60) * root.clockSecond

            Behavior on rotation {
                enabled: root._clockActive

                RotationAnimation {
                    direction: RotationAnimation.Clockwise
                    duration: MatusMotion.durationMedium1
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardDecel
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round(parent.width / 2 - 1)
                width: 95
                height: 2
                radius: 1
                color: root.colSecondHand
            }
        }

        // Center pivot dot
        Rectangle {
            z: 12
            anchors.centerIn: parent
            width: 10
            height: 10
            radius: 5
            color: root.colMinuteHand
        }
    }
}

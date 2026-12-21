pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    readonly property color colCookie: Theming.primary
    readonly property color colOnCookie: Theming.primaryOn
    readonly property color colHourHand: Theming.primaryContainer
    readonly property color colHourHandBorder: Theming.primaryOn
    readonly property color colMinuteHand: Theming.primaryOn
    readonly property color colSecondHand: Theming.tertiaryContainer
    readonly property color colPivot: Theming.primaryOn
    readonly property real timeSize: Math.min(Math.round(44 * Theming.fontMultiplier), Math.round(width * 0.12))
    readonly property int clockHour: systemClock.date.getHours() % 12
    readonly property int clockMinute: systemClock.date.getMinutes()
    readonly property int clockSecond: systemClock.date.getSeconds()
    readonly property string timeString: Qt.formatTime(systemClock.date, MatusConfig.services.clock.format)
    // Meridian split out of the formatted time, bar-clock style
    readonly property string meridian: {
        for (const part of timeString.split(/[: ]/))
            if (/^(am|pm)$/i.test(part))
                return part
        return ""
    }
    // Strip only the meridian token so formats without ":" stay verbatim
    readonly property string displayTime: root.meridian !== "" ? timeString.split(root.meridian).join("").trim() : timeString

    // Warm loader stays alive between opens, so restart entrance each time
    function resetEntrance() {
        clockAnim.reset()
        handsAnim.reset()
        dayAnim.reset()
        timeAnim.reset()
        ampmAnim.reset()
        dateAnim.reset()
    }

    function startEntrance() {
        clockAnim.start()
        handsAnim.start()
        dayAnim.start()
        timeAnim.start()
        ampmAnim.start()
        dateAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open (initial
    // binding evaluation may not deliver the isOpen edge to the handler above)
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    SystemClock {
        id: systemClock

        precision: SystemClock.Seconds
    }

    // Artwork layer, clipped to the card's rounded corners natively (zero FBO allocation)
    ClippingRectangle {
        id: artwork

        anchors.fill: parent
        radius: Theming.radiusLg
        color: "transparent"

        // M3 cookie clock bleeding 1/3 off the left edge
        Item {
            id: clockContainer

            readonly property real scaleFactor: width / 230.0
            readonly property real hourHandLength: Math.round(74 * scaleFactor)
            readonly property real hourHandWidth: Math.max(4, Math.round(10 * scaleFactor))
            readonly property real minuteHandLength: Math.round(95 * scaleFactor)
            readonly property real minuteHandWidth: Math.max(3, Math.round(5 * scaleFactor))
            readonly property real minuteTail: Math.round(15 * scaleFactor)
            readonly property real secondHandLength: Math.round(95 * scaleFactor)
            readonly property real secondHandWidth: Math.max(1.5, Math.round(2 * scaleFactor))

            width: Math.round(root.height * 1.55)
            height: width
            opacity: 0.0

            anchors {
                left: parent.left
                leftMargin: -Math.round(width / 3)
                verticalCenter: parent.verticalCenter
            }

            transform: Translate {
                id: clockTranslate

                x: -Math.round(40 * Theming.paddingMultiplier)
            }

            // Continuously rotating 9-sided cookie shape background
            Item {
                id: cookieContainer

                property real ambientRotation: 0

                anchors.fill: parent
                rotation: ambientRotation

                RotationAnimation on ambientRotation {
                    id: ambientSpin

                    // Pause (not stop) so reopening resumes the spin instead of
                    // snapping back to `from: 0`
                    paused: !root.isOpen
                    duration: MatusMotion.scaledMs(30000)
                    from: 0
                    to: 360
                    loops: Animation.Infinite
                }

                MaterialShape {
                    id: cookieShape

                    anchors.fill: parent
                    shape: MaterialShape.Shape.Cookie9Sided
                    color: root.colCookie
                }
            }

            // Dial markings and hands layer (static orientation)
            Item {
                id: clockFace

                anchors.fill: parent

                // Dial markings: 12 hour lines and 60 minute ticks
                Item {
                    id: dialMarks

                    anchors.fill: parent

                    // 12 hour lines
                    Repeater {
                        model: 12

                        delegate: Item {
                            required property int index

                            anchors.fill: parent
                            rotation: (360 / 12) * index

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: Math.round(12 * clockContainer.scaleFactor)
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(12 * clockContainer.scaleFactor)
                                height: Math.max(2, Math.round(3 * clockContainer.scaleFactor))
                                radius: height / 2
                                color: Theming.withAlpha(root.colOnCookie, 0.6)
                                antialiasing: true
                            }
                        }
                    }

                    // 60 minute ticks (skipping hour line positions)
                    Repeater {
                        model: 60

                        delegate: Item {
                            required property int index

                            visible: index % 5 !== 0
                            anchors.fill: parent
                            rotation: (360 / 60) * index

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: Math.round(12 * clockContainer.scaleFactor)
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(5 * clockContainer.scaleFactor)
                                height: Math.max(1, Math.round(1.5 * clockContainer.scaleFactor))
                                radius: height / 2
                                color: Theming.withAlpha(root.colOnCookie, 0.3)
                                antialiasing: true
                            }
                        }
                    }
                }

                // Classic hour hand
                Item {
                    id: hourHand

                    anchors.fill: parent
                    rotation: -90 + (360 / 12) * (root.clockHour + root.clockMinute / 60 + root.clockSecond / 3600)

                    Behavior on rotation {
                        enabled: root.isOpen

                        RotationAnimation {
                            direction: RotationAnimation.Clockwise
                            duration: MatusMotion.durationMedium2
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveEmphasized
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round(parent.width / 2 - clockContainer.hourHandWidth / 2)
                        width: clockContainer.hourHandLength
                        height: clockContainer.hourHandWidth
                        radius: height / 2
                        color: root.colHourHand
                        border.color: root.colHourHandBorder
                        border.width: Math.max(2, Math.round(3 * clockContainer.scaleFactor))
                        antialiasing: true
                    }
                }

                // Classic minute hand
                Item {
                    id: minuteHand

                    anchors.fill: parent
                    rotation: -90 + (360 / 60) * (root.clockMinute + root.clockSecond / 60)

                    Behavior on rotation {
                        enabled: root.isOpen

                        RotationAnimation {
                            direction: RotationAnimation.Clockwise
                            duration: MatusMotion.durationMedium2
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveEmphasized
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round(parent.width / 2 - clockContainer.minuteHandWidth / 2) - clockContainer.minuteTail
                        width: clockContainer.minuteHandLength
                        height: clockContainer.minuteHandWidth
                        radius: height / 2
                        color: root.colMinuteHand
                        antialiasing: true
                    }
                }

                // Line second hand
                Item {
                    id: secondHand

                    anchors.fill: parent
                    rotation: -90 + (360 / 60) * root.clockSecond

                    Behavior on rotation {
                        enabled: root.isOpen

                        RotationAnimation {
                            direction: RotationAnimation.Clockwise
                            duration: MatusMotion.durationMedium1
                            easing.type: Easing.OutQuad
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round(parent.width / 2 - 1)
                        width: clockContainer.secondHandLength
                        height: clockContainer.secondHandWidth
                        radius: height / 2
                        color: root.colSecondHand
                        antialiasing: true
                    }
                }

                // Center pivot dot
                Rectangle {
                    z: 10
                    anchors.centerIn: parent
                    width: Math.round(10 * clockContainer.scaleFactor)
                    height: width
                    radius: width / 2
                    color: root.colPivot
                    antialiasing: true
                }
            }

            SlideAnim {
                id: clockAnim

                target: clockContainer
                slide: clockTranslate
                offset: -Math.round(40 * Theming.paddingMultiplier)
                delayBase: 80
            }

            FadeAnim {
                id: handsAnim

                target: clockFace
                delayBase: 200
            }
        }
    }

    // Time and date block, clear of the cookie clock artwork
    ColumnLayout {
        anchors {
            left: parent.left
            leftMargin: clockContainer.width + clockContainer.anchors.leftMargin + Math.round(14 * Theming.paddingMultiplier)
            right: parent.right
            rightMargin: Math.round(16 * Theming.paddingMultiplier)
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: Math.round(-4 * Theming.paddingMultiplier)
        }

        spacing: Math.round(4 * Theming.paddingMultiplier)

        // Weekday pill — small calendar icon balances the label
        Rectangle {
            id: dayPill

            implicitWidth: dayRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
            implicitHeight: Math.round(28 * Theming.paddingMultiplier)
            radius: Theming.radiusPill
            color: Theming.withAlpha(Theming.primaryContainerOn, 0.12)
            opacity: 0.0

            transform: Translate {
                id: dayTranslate

                x: Math.round(20 * Theming.paddingMultiplier)
            }

            SlideAnim {
                id: dayAnim

                target: dayPill
                slide: dayTranslate
                offset: Math.round(20 * Theming.paddingMultiplier)
                delayBase: 120
            }

            RowLayout {
                id: dayRow

                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusIcon {
                    text: "calendar_today"
                    color: Theming.primaryContainerOn
                    font.pixelSize: Theming.fontSizeSmallie
                    Layout.alignment: Qt.AlignVCenter
                }

                MatusText {
                    text: Qt.formatDate(systemClock.date, "dddd")
                    color: Theming.primaryContainerOn
                    size: Theming.fontSizeSmallie
                    weight: MatusText.Weight.Medium
                }
            }
        }

        // Digital time with meridian below, same axes at half size
        ColumnLayout {
            spacing: Math.round(-8 * Theming.fontMultiplier)

            MatusText {
                id: timeText

                Layout.alignment: Qt.AlignLeft
                text: root.displayTime
                color: Theming.primaryContainerOn
                size: root.timeSize
                axes: ({
                        "wght": 800,
                        "wdth": 100
                    })
                opacity: 0.0
                scale: 0.9

                PopAnim {
                    id: timeAnim

                    target: timeText
                    delayBase: 180
                }
            }

            MatusText {
                id: meridianText

                visible: root.meridian !== ""
                Layout.alignment: Qt.AlignLeft
                text: root.meridian
                color: Theming.primaryContainerOn
                size: Theming.fontSizeHugeass
                axes: ({
                        "wght": 800,
                        "wdth": 100
                    })
                opacity: 0.0
                scale: 0.9

                PopAnim {
                    id: ampmAnim

                    target: meridianText
                    delayBase: 240
                }
            }
        }

        // Date row
        RowLayout {
            id: dateRow

            spacing: Math.round(5 * Theming.fontMultiplier)
            opacity: 0.0

            transform: Translate {
                id: dateTranslate

                x: Math.round(20 * Theming.paddingMultiplier)
            }

            SlideAnim {
                id: dateAnim

                target: dateRow
                slide: dateTranslate
                offset: Math.round(20 * Theming.paddingMultiplier)
                delayBase: 300
            }

            MatusText {
                id: dateText

                text: Qt.formatDate(systemClock.date, "dd MMMM yyyy")
                color: Theming.primaryContainerOn
                opacity: 0.85
                size: Theming.fontSizeSmaller
                weight: MatusText.Weight.Medium
            }
        }
    }
}

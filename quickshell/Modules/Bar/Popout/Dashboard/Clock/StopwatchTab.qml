pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    property bool retained: false

    // Warm-loader restart: reset to pre-entrance state before starting
    function resetEntrance() {
        circleAnim.reset()
        handAnim.reset()
        timeAnim.reset()
    }

    function startEntrance() {
        circleAnim.start()
        handAnim.start()
        timeAnim.start()
    }

    function syncRetain() {
        if (isOpen && !retained) {
            retained = true
            MatusStopwatchService.retain()
        } else if (!isOpen && retained) {
            retained = false
            MatusStopwatchService.release()
        }
    }

    onIsOpenChanged: {
        syncRetain()
        if (isOpen) {
            resetEntrance()
            Qt.callLater(startEntrance)
        }
    }

    // Safety net in case construction happens while already open (initial
    // binding evaluation may not deliver the isOpen edge to the handler above)
    Component.onCompleted: {
        syncRetain()
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    Component.onDestruction: {
        if (retained) {
            retained = false
            MatusStopwatchService.release()
        }
    }

    // Chronograph dial hero
    Item {
        id: dialZone

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: controlsCard.top
        }

        // Bleeds past the zone edges; ClockTools' card clips it
        readonly property real dialSize: Math.min(width, height) * 1.3

        Item {
            id: dial

            width: dialZone.dialSize
            height: width
            anchors.centerIn: parent
            // Pushed down — only the upper ~2/3 stays visible above the
            // controls card
            anchors.verticalCenterOffset: dialZone.height * 0.3
            opacity: 0.0

            transform: Translate {
                id: dialTranslate

                x: -Math.round(50 * Theming.paddingMultiplier)
            }

            // Solid face
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theming.primary
            }

            // Tick ring, one decorative revolution per minute
            Item {
                id: ticks

                anchors.fill: parent

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: MatusMotion.scaledMs(60000)
                    loops: Animation.Infinite
                    // Spin only while the stopwatch is actually running
                    running: root.isOpen && MatusStopwatchService.active
                }

                Repeater {
                    model: 90

                    delegate: Rectangle {
                        id: tick

                        required property int index

                        width: Math.max(1, ticks.width * 0.01)
                        height: ticks.width / 2 * 0.17
                        color: Theming.withAlpha(Theming.primaryOn, 0.45)
                        antialiasing: true

                        x: ticks.width / 2 - width / 2
                        y: ticks.height / 2 - ticks.height / 2 * 0.95

                        transform: Rotation {
                            origin.x: tick.width / 2
                            origin.y: ticks.height / 2 * 0.95
                            angle: tick.index * 4
                        }
                    }
                }
            }

            // Sweeping needle: one revolution per elapsed minute
            Rectangle {
                id: needle

                width: dial.width / 2 - Math.round(14 * Theming.paddingMultiplier)
                height: Math.max(3, Math.round(4 * Theming.paddingMultiplier))
                radius: height / 2
                color: Theming.tertiary
                opacity: 0.0
                antialiasing: true

                x: dial.width / 2
                y: dial.height / 2 - height / 2

                transform: Rotation {
                    origin.x: 0
                    origin.y: needle.height / 2
                    angle: MatusStopwatchService.elapsedMs % 60000 * 0.006
                }

                FadeAnim {
                    id: handAnim

                    target: needle
                    delayBase: 200
                }
            }

            // Center pivot cap
            Rectangle {
                width: Math.round(10 * Theming.paddingMultiplier)
                height: width
                radius: width / 2
                anchors.centerIn: parent
                color: Theming.primaryOn
            }

            // Digital time, on the upper face — clear of the pivot dot and
            // needle sweep at the center
            MatusText {
                id: timeText

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Math.round(dial.height * 0.3)
                text: MatusStopwatchService.timeString
                size: Math.min(Math.round(38 * Theming.fontMultiplier), Math.round(dial.width * 0.24))
                // wght 800 — the reference's maximum-bold digits (house Bold token is 700)
                axes: ({
                        "wght": 800,
                        "wdth": 100
                    })
                color: Theming.primaryOn
                opacity: 0.0
                scale: 0.9

                PopAnim {
                    id: timeAnim

                    target: timeText
                    delayBase: 160
                }
            }
        }

        SlideAnim {
            id: circleAnim

            target: dial
            slide: dialTranslate
            offset: -Math.round(50 * Theming.paddingMultiplier)
            delayBase: 80
        }
    }

    // Controls card footer
    Rectangle {
        id: controlsCard

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }

        bottomLeftRadius: Theming.radiusLg
        bottomRightRadius: Theming.radiusLg
        color: Theming.primaryContainer
        implicitHeight: controlsCol.implicitHeight + Theming.panelPadding * 2

        transform: Translate {
            id: controlSlide
        }

        RevealAnim {
            target: controlsCard
            trigger: root.isOpen
            slide: controlSlide
            vertical: true
            offset: Math.round(18 * Theming.paddingMultiplier)
            delayBase: 40
        }

        ColumnLayout {
            id: controlsCol

            anchors.fill: parent
            anchors.margins: Theming.panelPadding
            spacing: Theming.spacingSm

            // Main Start / Stop button
            MatusButton {
                Layout.fillWidth: true
                size: MatusButton.Size.L
                showIcon: false
                text: MatusStopwatchService.active ? "Stop" : "Start"
                textAlignment: Text.AlignHCenter
                customColor: MatusStopwatchService.active ? Theming.errorContainer : Theming.primary
                customTextColor: MatusStopwatchService.active ? Theming.errorContainerOn : Theming.primaryOn
                onClicked: {
                    if (MatusStopwatchService.active)
                        MatusStopwatchService.pause()
                    else
                        MatusStopwatchService.start()
                }
            }

            // Reset — expands in so the card never jumps when it appears
            MatusButton {
                id: resetBtn

                readonly property bool shown: MatusStopwatchService.elapsedMs > 0

                Layout.fillWidth: true
                Layout.preferredHeight: shown ? implicitHeight : 0
                opacity: shown ? 1 : 0
                enabled: shown
                size: MatusButton.Size.L
                showIcon: false
                text: "Reset"
                textAlignment: Text.AlignHCenter
                customColor: Theming.primary
                customTextColor: Theming.primaryOn
                onClicked: MatusStopwatchService.reset()

                Behavior on Layout.preferredHeight {
                    MatusAnim {
                        type: MatusAnim.StandardSmall
                    }
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }
    }
}

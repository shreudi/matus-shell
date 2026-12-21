pragma ComponentBehavior: Bound

import "calendar_layout.js" as CalendarLayout
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    property int monthShift: 0
    readonly property int gridSpacing: Theming.spacingSm
    readonly property int cellSize: Math.round(35 * Theming.paddingMultiplier)
    readonly property int gridWidth: 7 * cellSize + 6 * gridSpacing
    readonly property real switchSlideDistance: Math.round(28 * Theming.paddingMultiplier)
    readonly property var weekDayLabels: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    readonly property var viewingDate: CalendarLayout.getDateInXMonthsTime(monthShift, systemClock.date)
    readonly property var calendarLayout: CalendarLayout.getCalendarLayout(viewingDate, monthShift === 0, systemClock.date)
    readonly property string monthYearLabel: {
        const monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return monthNames[viewingDate.getMonth()] + " " + viewingDate.getFullYear()
    }

    signal dayClicked(int day)

    function shiftMonth(delta) {
        if (delta === 0)
            return
        monthShift += delta
        // Directional shared-axis: swapped content settles in from the travel direction
        const offset = delta > 0 ? switchSlideDistance : -switchSlideDistance
        titleSwitchAnim.offset = offset
        gridSwitchAnim.offset = offset
        titleSwitchAnim.reset()
        titleSwitchAnim.start()
        gridSwitchAnim.reset()
        gridSwitchAnim.start()
    }

    // Warm loader stays alive between opens, so restart entrance each time
    function resetEntrance() {
        titleAnim.reset()
    }

    function startEntrance() {
        titleAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    implicitWidth: gridWidth
    implicitHeight: headerRow.implicitHeight + Theming.spacing + weekDaysRow.implicitHeight + Theming.spacing + (6 * cellSize + 5 * gridSpacing)

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    // Wheel scroll moves by month
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => root.shiftMonth(wheel.angleDelta.y > 0 ? -1 : 1)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacing

        // Month/year header: title jumps back to today, chevrons move a month
        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            spacing: Theming.spacingSm

            Item {
                id: titleButton

                readonly property bool hovered: titleMa.containsMouse

                implicitWidth: titleText.implicitWidth + Math.round(10 * Theming.paddingMultiplier)
                implicitHeight: titleText.implicitHeight + Math.round(4 * Theming.paddingMultiplier)

                transform: Translate {
                    id: titleTranslate

                    x: Math.round(20 * Theming.fontMultiplier)
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theming.radiusSm
                    color: Theming.withAlpha(Theming.primary, titleButton.hovered ? Theming.opacityHover : 0)
                }

                MatusText {
                    id: titleText

                    anchors.centerIn: parent
                    text: root.monthYearLabel
                    size: Theming.fontSizeLarger
                    weight: MatusText.Weight.DemiBold
                }

                MouseArea {
                    id: titleMa

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shiftMonth(-root.monthShift)
                }

                SlideAnim {
                    id: titleAnim

                    target: titleButton
                    slide: titleTranslate
                    offset: Math.round(20 * Theming.fontMultiplier)
                    delayBase: 220
                }

                // Month-switch replay over the same translate — delay-free, direction set by shiftMonth
                SlideAnim {
                    id: titleSwitchAnim

                    target: titleButton
                    slide: titleTranslate
                }
            }

            Item {
                Layout.fillWidth: true
            }

            NavButton {
                icon: "chevron_left"
                onActivated: root.shiftMonth(-1)
            }

            NavButton {
                icon: "chevron_right"
                onActivated: root.shiftMonth(1)
            }
        }

        // Weekday labels aligned to the grid columns
        RowLayout {
            id: weekDaysRow

            Layout.alignment: Qt.AlignHCenter
            spacing: root.gridSpacing

            Repeater {
                model: root.weekDayLabels

                delegate: MatusText {
                    required property string modelData

                    Layout.preferredWidth: root.cellSize
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.DemiBold
                }
            }
        }

        // Month grid — always 6 rows; trailing out-of-month days render faded
        ColumnLayout {
            id: monthGrid

            transform: Translate {
                id: gridTranslate
            }

            spacing: root.gridSpacing
            Layout.alignment: Qt.AlignHCenter

            Repeater {
                model: 6

                delegate: RowLayout {
                    id: weekRow

                    required property int index

                    readonly property int weekIndex: index

                    spacing: root.gridSpacing
                    Layout.alignment: Qt.AlignHCenter

                    Repeater {
                        model: 7

                        delegate: HomeCalendarDay {
                            required property int index

                            readonly property var cell: root.calendarLayout[weekRow.weekIndex][index]

                            isOpen: root.isOpen
                            cellSize: root.cellSize
                            day: cell.day.toString()
                            todayState: cell.today
                            onClicked: {
                                if (todayState !== -1)
                                    root.dayClicked(cell.day)
                            }
                        }
                    }
                }
            }

            // Month-switch replay: grid fades + settles after the title
            SlideAnim {
                id: gridSwitchAnim

                target: monthGrid
                slide: gridTranslate
            }
        }
    }

    component NavButton: Item {
        id: navButton

        property string icon
        readonly property real buttonSize: Math.round(28 * Theming.paddingMultiplier)
        readonly property real stateOpacity: navMa.containsPress ? Theming.opacityPress : navMa.containsMouse ? Theming.opacityHover : 0

        signal activated

        implicitWidth: buttonSize
        implicitHeight: buttonSize

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theming.withAlpha(Theming.primary, navButton.stateOpacity)
        }

        MatusIcon {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: navButton.icon
            color: Theming.surfaceOn
            font.pixelSize: Theming.iconSizeLg
        }

        MouseArea {
            id: navMa

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: navButton.activated()
        }
    }
}

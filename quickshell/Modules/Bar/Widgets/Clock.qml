import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar

MouseArea {
    id: root

    property string clockFormat: MatusConfig.services.clock.format
    property string clockStyle: MatusConfig.bar.widgets.clock.style
    property bool showDate: MatusConfig.bar.widgets.clock.showDate
    property string pillSide: MatusConfig.bar.widgets.clock.pillSide
    property bool interactive: true
    property int orientation: 0
    property color groupOnColor: Theming.surfaceOn

    // Fixed display formats; only clockFormat preset is user-selectable
    readonly property string timeString: Qt.formatTime(systemClock.date, root.clockFormat)
    readonly property string dateString: Qt.formatDate(systemClock.date, "ddd, MMM d")

    // Split meridian out so time and am/pm live in separate material pills
    readonly property var timeParts: timeString.split(/[: ]/)
    readonly property string meridian: {
        for (const part of timeParts)
            if (/^(am|pm)$/i.test(part))
                return part
        return ""
    }
    readonly property string pillTime: timeParts.filter(part => !/^(am|pm)$/i.test(part)).join(":")

    // Leading-zero digit pairs for pixel form
    readonly property bool is12Hour: root.clockFormat.toLowerCase().indexOf("ap") !== -1
    readonly property string hourDigits: {
        let h = systemClock.date.getHours()
        if (is12Hour) {
            h = h % 12
            if (h === 0)
                h = 12
        }
        return ("0" + h).slice(-2)
    }
    readonly property string minuteDigits: ("0" + systemClock.date.getMinutes()).slice(-2)

    // Segmented seam corners — MatusBarSection injects group radii into these
    property alias slotStartRadius: ripple.slotStartRadius
    property alias slotEndRadius: ripple.slotEndRadius

    enabled: root.interactive
    hoverEnabled: root.interactive
    cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    clip: widthAnim.running || heightAnim.running
    implicitWidth: loader.implicitWidth
    implicitHeight: loader.implicitHeight
    width: implicitWidth
    height: implicitHeight

    onPressed: function (mouse) {
        if (root.interactive)
            ripple.triggerRipple(mouse.x, mouse.y)
    }
    onClicked: {
        if (root.interactive) {
            MatusSoundService.playUi("ui-click")
            MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["home", root])
        }
    }

    Behavior on implicitWidth {
        MatusAnim {
            id: widthAnim

            type: MatusAnim.Standard
        }
    }

    Behavior on implicitHeight {
        MatusAnim {
            id: heightAnim

            type: MatusAnim.Standard
        }
    }

    MatusSlotRipple {
        id: ripple

        anchors.fill: parent
        vertical: root.orientation === BarGeometry.Orientation.Vertical
        visible: root.interactive
    }

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    // Only the active form is instantiated
    Loader {
        id: loader

        sourceComponent: root.orientation === BarGeometry.Orientation.Vertical ? (root.clockStyle === "pixel" ? pixelColForm : colForm) : (root.clockStyle === "material" ? materialForm : root.clockStyle === "pixel" ? pixelForm : textForm)
    }

    // Vertical clock form
    Component {
        id: colForm

        Item {
            id: colRoot

            readonly property int vPad: Math.round(10 * Theming.paddingMultiplier)
            readonly property bool isMaterial: root.clockStyle === "material"
            // Material: "left" stacks the pill above the date, "right" below it.
            readonly property bool pillAbove: root.pillSide === "left"
            readonly property int padTop: isMaterial ? Math.round((root.showDate && !pillAbove ? 10 : 4) * Theming.paddingMultiplier) : vPad
            readonly property int padBottom: isMaterial ? Math.round((root.showDate && pillAbove ? 10 : 4) * Theming.paddingMultiplier) : vPad

            implicitWidth: Theming.barPillHeight
            implicitHeight: colLayout.implicitHeight + padTop + padBottom
            width: implicitWidth
            height: implicitHeight

            GridLayout {
                id: colLayout

                width: parent.width
                y: parent.padTop
                columns: 1
                rows: -1
                rowSpacing: Theming.spacingSm

                // Between HH/MM and meridian has abit of spacing
                ColumnLayout {
                    visible: !colRoot.isMaterial
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Theming.spacingSm

                    // Simple time HH, MM in one block
                    Item {
                        visible: !colRoot.isMaterial
                        Layout.column: 0
                        Layout.row: 0
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: colTimeBlock.implicitWidth
                        implicitHeight: colTimeBlock.implicitHeight
                        width: implicitWidth
                        height: implicitHeight

                        ColumnLayout {
                            id: colTimeBlock

                            anchors.centerIn: parent
                            spacing: -1

                            MatusText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: root.hourDigits
                                color: root.groupOnColor
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.Medium
                                font.features: {
                                    "tnum": 1
                                }
                            }

                            MatusText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: root.minuteDigits
                                color: root.groupOnColor
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.Medium
                                font.features: {
                                    "tnum": 1
                                }
                            }
                        }
                    }

                    // Simple meridian
                    MatusText {
                        visible: !colRoot.isMaterial && root.meridian !== ""
                        Layout.column: 0
                        Layout.row: 1
                        // Meridian hugs the minutes: fixed 2px over the row spacing
                        Layout.topMargin: Math.round(2 * Theming.fontMultiplier) - Theming.spacing
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: root.meridian
                        color: root.groupOnColor
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                    }
                }

                // Date: dd/MM below the time (simple), or beside the pill
                MatusText {
                    id: colDateText

                    visible: root.showDate
                    Layout.column: 0
                    Layout.row: colRoot.isMaterial ? (colRoot.pillAbove ? 1 : 0) : (root.meridian !== "" ? 2 : 1)
                    Layout.topMargin: colRoot.isMaterial ? (colRoot.pillAbove ? Theming.spacingSm : 0) : Theming.spacingXs
                    Layout.bottomMargin: colRoot.isMaterial ? (colRoot.pillAbove ? 0 : Theming.spacingSm) : Theming.spacingXs
                    Layout.leftMargin: colRoot.isMaterial ? 0 : Math.round(2 * Theming.fontMultiplier)
                    Layout.alignment: Qt.AlignHCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(systemClock.date, "dd/MM")
                    color: root.groupOnColor
                    size: Theming.fontSizeSmallest
                    weight: MatusText.Weight.Medium
                }

                // Material vertical time + meridian pills
                ColumnLayout {
                    id: colTimeStack

                    visible: colRoot.isMaterial
                    Layout.column: 0
                    Layout.row: colRoot.pillAbove ? 0 : 1
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Theming.spacingXs

                    Rectangle {
                        id: colTimePill

                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Math.round(28 * Theming.paddingMultiplier)
                        implicitHeight: colTimeColumn.implicitHeight + Math.round((root.meridian !== "" ? 18 : 10) * Theming.paddingMultiplier)
                        radius: Theming.radiusPill
                        color: Theming.primary

                        ColumnLayout {
                            id: colTimeColumn

                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: root.meridian !== "" ? -Math.round(3 * Theming.paddingMultiplier) : 0
                            spacing: -Math.round(2 * Theming.paddingMultiplier)

                            MatusText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: root.hourDigits
                                color: Theming.primaryOn
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.DemiBold
                                font.features: {
                                    "tnum": 1
                                }
                            }

                            MatusText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: root.minuteDigits
                                color: Theming.primaryOn
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.DemiBold
                                font.features: {
                                    "tnum": 1
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.meridian !== ""
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: -Math.round(8 * Theming.paddingMultiplier)
                        implicitWidth: Math.round(28 * Theming.paddingMultiplier)
                        implicitHeight: Math.round(28 * Theming.paddingMultiplier)
                        radius: Theming.radiusPill
                        color: Theming.tertiaryContainer

                        MatusText {
                            id: colMeridianText

                            anchors.centerIn: parent
                            text: root.meridian
                            color: Theming.primary
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Medium
                        }
                    }
                }
            }
        }
    }

    // Vertical pixel clock form
    Component {
        id: pixelColForm

        Item {
            readonly property int vPad: Math.round(10 * Theming.paddingMultiplier)

            implicitWidth: Theming.barPillHeight
            implicitHeight: pixelColLayout.implicitHeight + vPad * 2
            width: implicitWidth
            height: implicitHeight

            ColumnLayout {
                id: pixelColLayout

                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.vPad
                spacing: Theming.spacingXs

                DigitPair {
                    Layout.alignment: Qt.AlignHCenter
                    fontSize: Math.round(22 * Theming.fontMultiplier)
                    digit1: root.hourDigits.charAt(0)
                    digit2: root.hourDigits.charAt(1)
                }

                DigitPair {
                    Layout.alignment: Qt.AlignHCenter
                    fontSize: Math.round(22 * Theming.fontMultiplier)
                    digit1: root.minuteDigits.charAt(0)
                    digit2: root.minuteDigits.charAt(1)
                }

                // Titan One display meridian
                Text {
                    visible: root.meridian !== ""
                    Layout.alignment: Qt.AlignHCenter
                    bottomPadding: Math.round(4 * Theming.fontMultiplier)
                    text: root.meridian
                    color: Theming.primary
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                    style: Text.Raised
                    styleColor: Theming.outline
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    // Plain text form: [date] • [time]
    Component {
        id: textForm

        Item {
            // Horizontal breathing room inside the group pill
            readonly property int hPad: Math.round(10 * Theming.paddingMultiplier)

            implicitWidth: textRow.implicitWidth + hPad * 2
            implicitHeight: Theming.barPillHeight
            width: implicitWidth
            height: implicitHeight

            RowLayout {
                id: textRow

                x: parent.hPad
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: Math.round(1 * Theming.fontMultiplier) // optical centering
                spacing: Theming.spacingSm

                MatusText {
                    id: dateText

                    visible: root.showDate

                    text: root.dateString
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                }

                MatusText {
                    id: dateDot

                    visible: root.showDate

                    text: "•"
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                }

                MatusText {
                    id: timeText

                    text: root.timeString
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                }

                // Hover pop cascade: date -> dot -> time
                PopAnim {
                    id: datePop

                    target: dateText
                }

                PopAnim {
                    id: dotPop

                    delayBase: 40
                    target: dateDot
                }

                PopAnim {
                    id: timePop

                    delayBase: 80
                    target: timeText
                }

                HoverCascade {
                    pops: [datePop, dotPop, timePop]
                }
            }
        }
    }

    // Horizontal material clock form
    Component {
        id: materialForm

        Item {
            // Time-pill side relative to the date
            readonly property bool timeFirst: root.pillSide === "left"
            // Asymmetric wrap padding: more room on the date side, tighter on the time pill
            readonly property int padLeft: Math.round((root.showDate && !timeFirst ? 10 : 4) * Theming.paddingMultiplier)
            readonly property int padRight: Math.round((root.showDate && timeFirst ? 10 : 4) * Theming.paddingMultiplier)

            implicitWidth: materialRow.implicitWidth + padLeft + padRight
            implicitHeight: Theming.barPillHeight
            width: implicitWidth
            height: implicitHeight

            RowLayout {
                id: materialRow

                x: parent.padLeft
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theming.spacingSm
                layoutDirection: parent.timeFirst ? Qt.RightToLeft : Qt.LeftToRight

                MatusText {
                    id: dateText

                    visible: root.showDate

                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    text: root.dateString
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    renderType: Text.QtRendering
                }

                RowLayout {
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    spacing: 0
                    layoutDirection: Qt.LeftToRight

                    // Time pill — extra tail room when the meridian overlaps it
                    Rectangle {
                        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

                        implicitWidth: timeText.implicitWidth + Math.round((root.meridian !== "" ? 24 : 14) * Theming.paddingMultiplier)
                        implicitHeight: Math.round(28 * Theming.paddingMultiplier)
                        radius: Theming.radiusPill
                        color: Theming.primary

                        MatusText {
                            id: timeText

                            anchors.centerIn: parent
                            text: root.pillTime
                            color: Theming.primaryOn
                            size: Theming.fontSizeSmallie
                            weight: MatusText.Weight.DemiBold
                            font.features: {
                                "tnum": 1
                            }
                        }
                    }

                    // Extra Meridian pill overlaps the time pill from the right
                    Rectangle {
                        visible: root.meridian !== ""
                        z: 1

                        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                        Layout.leftMargin: -Math.round(10 * Theming.paddingMultiplier)
                        implicitWidth: meridianText.implicitWidth + Math.round(10 * Theming.paddingMultiplier)
                        implicitHeight: Math.round(28 * Theming.paddingMultiplier)
                        radius: Theming.radiusPill
                        color: Theming.tertiaryContainer

                        MatusText {
                            id: meridianText

                            anchors.centerIn: parent
                            text: root.meridian
                            color: Theming.primary
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Medium
                        }
                    }
                }
            }

            // Hover pop — staggered date → time cascade on the shared preset
            PopAnim {
                id: datePop

                target: dateText
            }

            PopAnim {
                id: timePop

                delayBase: 80
                target: timeText
            }

            HoverCascade {
                pops: [datePop, timePop]
            }
        }
    }

    // Horizontal pixel clock form (two-tone overlapping Titan digits)
    Component {
        id: pixelForm

        Item {
            // Wide horizontal breathing room — the large Titan digits need it
            readonly property int hPad: Math.round(10 * Theming.paddingMultiplier)

            implicitWidth: pixelRow.implicitWidth + hPad * 2
            implicitHeight: Theming.barPillHeight
            width: implicitWidth
            height: implicitHeight

            RowLayout {
                id: pixelRow

                x: parent.hPad

                // Optical lift — Titan One digits read slightly low at dead center
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -Math.round(1 * Theming.fontMultiplier)
                spacing: 0
                // Springy hover lift
                scale: root.containsMouse ? 1.03 : 1

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                DigitPair {
                    digit1: root.hourDigits.charAt(0)
                    digit2: root.hourDigits.charAt(1)
                }

                // matus-text-keep: Titan One display digits with Raised style — specialized clock face.
                Text {
                    Layout.leftMargin: Math.round(2 * Theming.fontMultiplier)
                    Layout.rightMargin: Math.round(2 * Theming.fontMultiplier)
                    text: ":"
                    color: Theming.primary
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: Math.round(30 * Theming.fontMultiplier)
                    bottomPadding: Math.round(4 * Theming.fontMultiplier)
                    style: Text.Raised
                    styleColor: Theming.outline
                    renderType: Text.NativeRendering
                }

                DigitPair {
                    digit1: root.minuteDigits.charAt(0)
                    digit2: root.minuteDigits.charAt(1)
                }

                // matus-text-keep: Titan One display font with Raised style — specialized clock face.
                Text {
                    visible: root.meridian !== ""

                    Layout.bottomMargin: Math.round(4 * Theming.fontMultiplier)
                    Layout.alignment: Qt.AlignBottom
                    text: root.meridian
                    color: Theming.primary
                    font.family: Theming.fontFamilyDisplay
                    font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                    style: Text.Raised
                    styleColor: Theming.outline
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    // Overlapping digit pair: digit1 masked by oversized digit2, visible digit2 tucked into notch
    component DigitPair: Item {
        id: pair

        property string digit1
        property string digit2
        property int fontSize: Math.round(30 * Theming.fontMultiplier)
        readonly property int tuck: Math.round(3 * Theming.fontMultiplier)

        implicitWidth: firstText.implicitWidth - tuck + secondText.implicitWidth
        implicitHeight: firstText.implicitHeight

        // Source digit — never rendered directly; only feeds the MultiEffect
        // matus-text-keep: Titan One display digit feeding a MultiEffect mask — specialized clock face.
        Text {
            id: firstText

            text: pair.digit1
            color: root.groupOnColor
            font.family: Theming.fontFamilyDisplay
            font.pixelSize: pair.fontSize
            style: Text.Raised
            styleColor: Theming.outline
            renderType: Text.NativeRendering
            layer.enabled: true
            visible: false
        }

        // Alpha-only oversized digit2 mask carving the notch in digit1
        // matus-text-keep: Titan One display mask glyph (alpha-only) — specialized clock face.
        Item {
            id: maskItem

            width: firstText.implicitWidth
            height: firstText.implicitHeight
            layer.enabled: true
            visible: false

            Text {
                text: pair.digit2
                color: "white"
                font.family: Theming.fontFamilyDisplay
                font.pixelSize: pair.fontSize + Math.round(10 * Theming.fontMultiplier)
                x: firstText.implicitWidth - Math.round(5 * Theming.fontMultiplier)
                y: -Math.round(5 * Theming.fontMultiplier)
                renderType: Text.NativeRendering
            }
        }

        MultiEffect {
            source: firstText
            width: firstText.implicitWidth
            height: firstText.implicitHeight
            maskEnabled: true
            maskSource: maskItem
            maskInverted: true
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        // Second digit — visible, tucked into the carved notch
        // matus-text-keep: Titan One display digit with Raised style — specialized clock face.
        Text {
            id: secondText

            x: firstText.implicitWidth - tuck
            text: pair.digit2
            color: Theming.primary
            font.family: Theming.fontFamilyDisplay
            font.pixelSize: pair.fontSize
            style: Text.Raised
            styleColor: Theming.outline
            renderType: Text.NativeRendering
        }
    }

    // Hover cascade — replays a staggered PopAnim set when the pointer enters
    component HoverCascade: Connections {
        property var pops: []

        function onContainsMouseChanged() {
            if (!root.containsMouse)
                return
            for (let i = 0; i < pops.length; i++) {
                pops[i].reset()
                pops[i].start()
            }
        }

        target: root
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Stacked clock widget (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property string timeColorRole: root.cfg.timeColor
    property string labelColorRole: root.cfg.labelColor

    readonly property var cfg: MatusConfig.backgroundWidgets.clock.stacked

    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1

    readonly property bool uppercaseMeridiem: MatusConfig.services.clock.format.indexOf("AP") !== -1

    readonly property date now: clock.date

    readonly property string displayHours: {
        const h = now.getHours()
        if (!root.is12Hour)
            return h.toString().padStart(2, "0")
        return (h % 12 || 12).toString().padStart(2, "0")
    }

    readonly property string displayMinutes: now.getMinutes().toString().padStart(2, "0")

    readonly property string meridian: now.getHours() >= 12 ? (root.uppercaseMeridiem ? "PM" : "pm") : (root.uppercaseMeridiem ? "AM" : "am")

    readonly property string dayName: now.toLocaleDateString(Qt.locale(), "ddd").toLowerCase()

    readonly property string dayNumber: root.ordinal(now.getDate())

    readonly property color timeColor: Theming.roleColor(root.timeColorRole)

    readonly property color labelColor: Theming.roleColor(root.labelColorRole)

    readonly property real contentWidth: dummyContent.implicitWidth

    readonly property real contentHeight: dummyContent.implicitHeight

    // Flex is a variable font — weights go through the wght axis, not font.weight
    function weightAxes(weight) {
        if (weight === "light")
            return Theming.fontAxesLight
        if (weight === "regular")
            return Theming.fontAxesRegular
        if (weight === "bold")
            return Theming.fontAxesBold
        return Theming.fontAxesMedium
    }

    function layoutAlignment() {
        if (root.cfg.alignment === "center")
            return Qt.AlignHCenter
        if (root.cfg.alignment === "right")
            return Qt.AlignRight
        return Qt.AlignLeft
    }

    function ordinal(n) {
        const s = ["th", "st", "nd", "rd"]
        const v = n % 100
        return n.toString().padStart(2, "0") + (s[(v - 20) % 10] || s[v] || s[0])
    }

    widgetScale: MatusConfig.backgroundWidgets.clock.stacked.scale ?? 1.0

    implicitWidth: contentWidth
    implicitHeight: contentHeight
    width: implicitWidth
    height: implicitHeight

    // Measure stable intrinsic bounds using widest reference strings so the
    // widget never shifts as digits or day names change width
    ClockContent {
        id: dummyContent

        measureMode: true
        visible: false
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Supersampled for crisp scaling
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        ClockContent {
            anchors.fill: parent
        }
    }

    // Shared clock text layout component
    component ClockContent: ColumnLayout {
        id: content

        property bool measureMode: false

        spacing: 0

        // Day name ("mon")
        MatusText {
            visible: root.cfg.showDate
            text: content.measureMode ? "wed" : root.dayName
            color: root.labelColor
            opacity: 0.8
            size: root.cfg.labelFontSize * root.renderScale
            axes: root.weightAxes(root.cfg.labelFontWeight)
            Layout.alignment: root.layoutAlignment()
            Layout.topMargin: -(root.cfg.labelFontSize * 0.22 * root.renderScale)
        }

        // Ordinal day number ("08th") — pulled up into the day name
        MatusText {
            visible: root.cfg.showDate
            text: content.measureMode ? "28th" : root.dayNumber
            color: root.labelColor
            size: root.cfg.fontSize * root.renderScale
            axes: root.weightAxes(root.cfg.labelFontWeight)
            Layout.alignment: root.layoutAlignment()
            Layout.topMargin: -(root.cfg.fontSize * 0.2 * root.renderScale)
        }

        // Time line
        MatusText {
            text: content.measureMode ? "00:00" : root.displayHours + ":" + root.displayMinutes
            color: root.timeColor
            size: root.cfg.fontSize * root.renderScale
            axes: root.weightAxes(root.cfg.fontWeight)
            Layout.alignment: root.layoutAlignment()
            Layout.topMargin: -(root.cfg.fontSize * 0.22 * root.renderScale)
            Layout.bottomMargin: root.is12Hour ? 0 : -(root.cfg.fontSize * 0.15 * root.renderScale)
        }

        // Meridian tag — 12h only
        MatusText {
            visible: root.is12Hour
            text: content.measureMode ? (root.uppercaseMeridiem ? "PM" : "pm") : root.meridian
            color: root.labelColor
            opacity: 0.8
            size: (root.cfg.labelFontSize + 6) * root.renderScale
            axes: root.weightAxes(root.cfg.labelFontWeight)
            Layout.alignment: root.layoutAlignment()
            Layout.topMargin: -(root.cfg.labelFontSize * 0.3 * root.renderScale)
            Layout.bottomMargin: -(root.cfg.labelFontSize * 0.15 * root.renderScale)
        }
    }
}

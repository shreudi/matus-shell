pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    readonly property bool cpuWarning: MatusResourceService.cpuUsage >= MatusConfig.bar.widgets.monitors.cpuWarningThreshold
    readonly property bool memoryWarning: MatusResourceService.memUsage >= MatusConfig.bar.widgets.monitors.memoryWarningThreshold
    readonly property bool tempWarning: MatusResourceService.cpuTemp >= MatusConfig.bar.widgets.monitors.tempWarningThreshold
    readonly property bool gpuWarning: MatusGpuService.gpuUsage >= MatusConfig.bar.widgets.monitors.gpuWarningThreshold
    readonly property bool gpuTempWarning: MatusGpuService.gpuTemp >= MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold

    // Tighter start pad next to round ring; full pad for flat percentage-only text
    padLeft: Math.round(((MatusConfig.bar.widgets.monitors.showValue && MatusConfig.bar.widgets.monitors.percentageOnly) ? 10 : 4) * Theming.paddingMultiplier)
    padRight: Math.round((MatusConfig.bar.widgets.monitors.showValue ? 10 : 4) * Theming.paddingMultiplier)
    padTop: root.padLeft
    padBottom: root.padRight
    spacing: Theming.spacingSm
    onClicked: MatusOverlays.requestOverlay("systemMonitor")

    MonitorSlot {
        slotIndex: 0
        shown: MatusConfig.bar.widgets.monitors.showCpu
        value: MatusResourceService.cpuUsage / 100
        iconName: "memory"
        warning: root.cpuWarning
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }

    MonitorSlot {
        slotIndex: 1
        shown: MatusConfig.bar.widgets.monitors.showMemory
        value: MatusResourceService.memUsage / 100
        iconName: "memory_alt"
        warning: root.memoryWarning
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }

    MonitorSlot {
        slotIndex: 2
        shown: MatusConfig.bar.widgets.monitors.showTemp
        value: MatusResourceService.cpuTemp / 100
        iconName: "thermostat"
        warning: root.tempWarning
        labelSuffix: "°"
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }

    MonitorSlot {
        slotIndex: 3
        shown: MatusConfig.bar.widgets.monitors.showGpu
        value: MatusGpuService.gpuUsage / 100
        iconName: "developer_board"
        warning: root.gpuWarning
        dimmed: !MatusGpuService.gpuReporting
        valueText: !MatusGpuService.gpuReporting ? (MatusGpuService.gpuState === "sleeping" ? "zzZ" : "--") : ""
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }

    MonitorSlot {
        slotIndex: 4
        shown: MatusConfig.bar.widgets.monitors.showGpuTemp
        value: MatusGpuService.gpuTemp / 100
        iconName: "device_thermostat"
        warning: root.gpuTempWarning
        labelSuffix: "°"
        dimmed: MatusGpuService.gpuTemp <= 0 // 0 means no data
        valueText: MatusGpuService.gpuTemp <= 0 ? "--" : ""
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }

    // Metric slot: ring/icon + optional usage label
    component MonitorSlot: GridLayout {
        id: slot

        property int slotIndex: 0
        property bool shown: true
        property real value: 0
        property string iconName: ""
        property bool warning: false
        property string labelSuffix: "%"
        property bool dimmed: false
        property string valueText: ""

        readonly property color accent: warning ? Theming.error : Theming.primary
        readonly property bool percentOnly: MatusConfig.bar.widgets.monitors.showValue && MatusConfig.bar.widgets.monitors.percentageOnly

        property real sweep: 0
        property bool hoverActive: false
        readonly property real degree: Math.max(0, Math.min(360, value * 360))

        // Reset to zero with Behavior off, then spring to live value
        function replayReveal() {
            sweepBehavior.enabled = false
            sweep = 0
            sweepBehavior.enabled = true
            sweep = degree
        }

        visible: shown
        columns: root.orientation === BarGeometry.Orientation.Vertical ? 1 : -1
        rows: root.orientation === BarGeometry.Orientation.Vertical ? -1 : 1
        columnSpacing: Theming.spacingSm
        rowSpacing: Theming.spacingSm
        opacity: slot.dimmed ? 0.4 : 1.0

        onDegreeChanged: sweep = degree

        // Startup reveal — replays the sweep once values and Behaviors exist.
        Component.onCompleted: replayReveal()

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Connections {
            function onHoveredChanged() {
                if (root.hovered) {
                    replayTimer.restart()
                } else {
                    replayTimer.stop()
                    slot.hoverActive = false
                }
            }

            target: root
        }

        Loader {
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            active: slot.shown && !slot.percentOnly
            visible: !slot.percentOnly
            sourceComponent: MatusConfig.bar.widgets.monitors.style === "outline" ? outlineComp : MatusConfig.bar.widgets.monitors.style === "simple" ? simpleComp : filledComp
        }

        MatusSwapText {
            visible: MatusConfig.bar.widgets.monitors.showValue
            animated: MatusConfig.bar.widgets.monitors.animateValue
            text: slot.valueText !== "" ? slot.valueText : Math.round(slot.value * 100) + slot.labelSuffix
            color: root.groupOnColor
            size: root.orientation === BarGeometry.Orientation.Vertical ? Theming.fontSizeSmallie : Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            // Tabular figures prevent width jitter as values change
            features: ({
                    "tnum": 1
                })
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            // Optical centering when no ring/icon anchors the text
            Layout.topMargin: slot.percentOnly ? Math.round(1 * Theming.paddingMultiplier) : 0
        }

        // Stagger hover replay by 45ms per ring
        Timer {
            id: replayTimer

            interval: slot.slotIndex * 45
            onTriggered: {
                slot.hoverActive = true
                slot.replayReveal()
            }
        }

        Behavior on sweep {
            id: sweepBehavior

            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Component {
            id: filledComp

            FilledRing {
                sweep: slot.sweep
                hovered: slot.hoverActive
                iconName: slot.iconName
                accent: slot.accent
            }
        }

        Component {
            id: outlineComp

            OutlineRing {
                sweep: slot.sweep
                hovered: slot.hoverActive
                iconName: slot.iconName
                accent: slot.accent
            }
        }

        Component {
            id: simpleComp

            SimpleIcon {
                hovered: slot.hoverActive
                iconName: slot.iconName
                accent: slot.accent
            }
        }
    }

    // Filled pie-slice ring clockwise from 12 o'clock
    component FilledRing: Item {
        id: ring

        property real sweep: 0
        property bool hovered: false
        property string iconName: ""
        property color accent: Theming.primary

        readonly property real ringSize: Math.round(26 * Theming.paddingMultiplier)
        readonly property real lineWidth: Math.round(2 * Theming.paddingMultiplier)
        readonly property real arcRadius: (ringSize - lineWidth) / 2
        readonly property real center: ringSize / 2
        readonly property color fillColor: Theming.withAlpha(ring.accent, 0.3)

        implicitWidth: ringSize
        implicitHeight: ringSize

        // Track: dim full-circle backdrop for the pie to read against.
        Rectangle {
            anchors.fill: parent
            radius: ring.ringSize / 2
            color: Theming.withAlpha(ring.fillColor, 0.15)
        }

        // Active fill: pie wedge swept clockwise from 12 o'clock.
        Shape {
            anchors.fill: parent
            asynchronous: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: ring.fillColor
                strokeWidth: ring.lineWidth
                fillColor: ring.fillColor
                capStyle: ShapePath.RoundCap
                startX: ring.center
                startY: ring.center

                PathAngleArc {
                    moveToStart: false
                    centerX: ring.center
                    centerY: ring.center
                    radiusX: ring.arcRadius
                    radiusY: ring.arcRadius
                    startAngle: -90
                    sweepAngle: ring.sweep
                }
                PathLine {
                    x: ring.center
                    y: ring.center
                }
            }
        }

        MatusIcon {
            text: ring.iconName
            fill: ring.hovered ? 1 : 0
            color: root.groupOnColor
            font.pixelSize: Theming.iconSize
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on fill {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }
    }

    // Outline ring: value + track arcs inset by gapAngle so round caps never touch
    component OutlineRing: Item {
        id: outline

        property real sweep: 0
        property bool hovered: false
        property string iconName: ""
        property color accent: Theming.primary

        readonly property real ringSize: Math.round(26 * Theming.paddingMultiplier)
        readonly property real lineWidth: Math.round(2 * Theming.paddingMultiplier)
        readonly property real arcRadius: (ringSize - lineWidth) / 2
        readonly property real center: ringSize / 2
        readonly property real gapAngle: 10

        implicitWidth: ringSize
        implicitHeight: ringSize

        Shape {
            anchors.fill: parent
            asynchronous: true
            preferredRendererType: Shape.CurveRenderer

            // Value arc, inset by the gap on both ends.
            ShapePath {
                strokeColor: outline.accent
                strokeWidth: outline.lineWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: outline.center
                    centerY: outline.center
                    radiusX: outline.arcRadius
                    radiusY: outline.arcRadius
                    startAngle: -90 + outline.gapAngle
                    sweepAngle: Math.max(0, outline.sweep - outline.gapAngle * 2)
                }
            }

            // Track arc covering the remainder, inset by the gap.
            ShapePath {
                strokeColor: Theming.withAlpha(outline.accent, 0.5)
                strokeWidth: outline.lineWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: outline.center
                    centerY: outline.center
                    radiusX: outline.arcRadius
                    radiusY: outline.arcRadius
                    startAngle: -90 + outline.sweep + outline.gapAngle
                    sweepAngle: Math.max(0, 360 - outline.sweep - outline.gapAngle * 2)
                }
            }
        }

        MatusIcon {
            text: outline.iconName
            fill: outline.hovered ? 1 : 0
            color: root.groupOnColor
            font.pixelSize: Theming.iconSize
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on fill {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }
    }

    // Simple style: bare icon with no frame or ring
    component SimpleIcon: Item {
        id: simple

        property bool hovered: false
        property string iconName: ""
        property color accent: Theming.primary

        implicitWidth: simpleIcon.implicitWidth
        implicitHeight: simpleIcon.implicitHeight

        MatusIcon {
            id: simpleIcon

            text: simple.iconName
            fill: simple.hovered ? 1 : 0
            color: simple.accent
            font.pixelSize: Theming.iconSize
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            Behavior on fill {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }
    }
}

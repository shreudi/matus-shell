pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// System resources stat cards (CPU, RAM, GPU, Disk, Battery) with wave/linear/shape fills
BackgroundWidgetRoot {
    id: root

    property bool vertical: false
    property string cardType: ""
    property string style: MatusConfig.backgroundWidgets.resources.style || "material"

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    readonly property real cardSpacing: root.cellSpacing

    readonly property real cardHeight: root.cellHeight

    readonly property real cardWidth: root.cellWidth

    readonly property real cornerRadius: 26

    // Hairline card chrome — glass only (material and blur have zero borders)
    readonly property real cardBorderWidth: root.isGlass ? 1 : 0

    readonly property color warningCardBg: root.isMaterial ? Theming.errorContainer : (root.isBlur ? Theming.withAlpha(Theming.errorContainer, 0.35) : Theming.withAlpha(Theming.errorContainer, 0.45))

    readonly property bool cpuWarning: MatusResourceService.cpuUsage >= MatusConfig.bar.widgets.monitors.cpuWarningThreshold || (MatusResourceService.cpuTemp >= MatusConfig.bar.widgets.monitors.tempWarningThreshold && MatusResourceService.cpuTemp > 0)

    readonly property bool memWarning: MatusResourceService.memUsage >= MatusConfig.bar.widgets.monitors.memoryWarningThreshold

    readonly property bool gpuWarning: MatusGpuService.gpuAvailable && (MatusGpuService.gpuUsage >= MatusConfig.bar.widgets.monitors.gpuWarningThreshold || (MatusGpuService.gpuTemp >= MatusConfig.bar.widgets.monitors.gpuTempWarningThreshold && MatusGpuService.gpuTemp > 0))

    readonly property bool isWaveMode: (MatusConfig.backgroundWidgets.resources.fillMode ?? "wave") === "wave"

    readonly property bool isShapeMode: (MatusConfig.backgroundWidgets.resources.fillMode ?? "wave") === "shape"

    property real phase: 0

    property bool animationsReady: false

    function getDiskSubtitle() {
        var total = MatusResourceService.diskTotalGb
        if (total <= 0)
            return "Storage"
        var totalStr = total >= 900 ? (total / 1024).toFixed(1) + " TB" : Math.round(total) + " GB"
        return MatusResourceService.diskUsedGb.toFixed(1) + " / " + totalStr
    }

    function getMemorySubtitle() {
        if (MatusResourceService.memTotalMb <= 0)
            return "Memory"
        return (MatusResourceService.memUsedMb / 1024).toFixed(1) + " / " + Math.round(MatusResourceService.memTotalMb / 1024) + " GB"
    }

    function getBatterySubtitle() {
        if (!MatusBatteryService.isPresent)
            return "AC Power (Desktop)"
        if (MatusBatteryService.isCharging)
            return "Charging"
        if (MatusBatteryService.status !== "" && MatusBatteryService.status !== "Unknown")
            return MatusBatteryService.status
        return "Battery Level"
    }

    function cleanGpuName(rawName) {
        if (!rawName || rawName.trim() === "")
            return "Graphics"
        var name = rawName.trim()
        name = name.replace(/^NVIDIA\s+GeForce\s+/i, "")
        name = name.replace(/^NVIDIA\s+/i, "")
        name = name.replace(/^AMD\s+Radeon\s+/i, "")
        name = name.replace(/^AMD\s+/i, "")
        name = name.replace(/^Intel(?:\(R\))?\s+(?:Arc(?:\(TM\))?\s+)?/i, "")
        name = name.replace(/\s+Graphics$/i, "")
        name = name.replace(/\s+Corporation$/i, "")
        return name.trim() !== "" ? name.trim() : rawName.trim()
    }

    function getGpuSubtitle() {
        if (!MatusGpuService.gpuAvailable)
            return "Not Available"
        return cleanGpuName(MatusGpuService.gpuName)
    }

    function cardBgFor(containerColor) {
        return root.isMaterial ? containerColor : (root.isBlur ? Theming.withAlpha("#ffffff", 0.12) : Theming.withAlpha(Theming.surfaceContainer, 0.85))
    }

    function dryInkFor(containerOn) {
        return root.isMaterial ? containerOn : Theming.surfaceOn
    }

    function dryBadgeFillFor(waveColor) {
        return root.isMaterial ? waveColor : Theming.withAlpha(waveColor, 0.20)
    }

    function dryBadgeIconFor(onColor, waveColor) {
        return root.isMaterial ? onColor : waveColor
    }

    widgetScale: MatusConfig.backgroundWidgets.resources.scale ?? 1.0

    implicitWidth: root.cardType !== "" ? root.cardWidth : (contentLoader.item ? contentLoader.item.implicitWidth : root.cardWidth)
    implicitHeight: root.cardType !== "" ? root.cardHeight : (contentLoader.item ? contentLoader.item.implicitHeight : root.cardHeight)
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: {
        Qt.callLater(() => {
            if (root)
                root.animationsReady = true
        })
    }

    onVerticalChanged: {
        if (root.isShapeMode && root.animationsReady) {
            var activeGrid = contentLoader.item
            if (activeGrid && activeGrid.children) {
                for (let i = 0; i < activeGrid.children.length; i++) {
                    let child = activeGrid.children[i]
                    if (child && child.shapeRotationAngle !== undefined) {
                        child.shapeRotationAngle = (child.shapeRotationAngle === 0) ? 16 : ((child.shapeRotationAngle > 0) ? -16 : 16)
                    }
                }
            }
        }
    }

    // Shared single phase ticker across all cards (only runs when wave animations are active)
    FrameAnimation {
        running: root.visible && root.isWaveMode
        onTriggered: root.phase += 0.04 * frameTime * 60
    }

    // Shared content loader
    Loader {
        id: contentLoader

        anchors.fill: parent
        sourceComponent: gridContent
    }

    Component {
        id: gridContent

        // Card grid: dynamic row or column adapting to enabled card count and orientation
        Grid {
            id: cardGrid

            anchors.left: parent.left
            anchors.top: parent.top
            columns: root.cardType !== "" ? 1 : (root.vertical ? 1 : 10)
            rows: root.cardType !== "" ? 1 : (root.vertical ? 10 : 1)
            spacing: root.cardType !== "" ? 0 : root.cardSpacing
            state: root.cardType !== "" ? "single" : (root.vertical ? "vertical" : "horizontal")

            states: [
                State {
                    name: "horizontal"

                    PropertyChanges {
                        target: cardGrid
                        columns: 10
                        rows: 1
                        spacing: root.cardSpacing
                    }
                },
                State {
                    name: "vertical"

                    PropertyChanges {
                        target: cardGrid
                        columns: 1
                        rows: 10
                        spacing: root.cardSpacing
                    }
                },
                State {
                    name: "single"

                    PropertyChanges {
                        target: cardGrid
                        columns: 1
                        rows: 1
                        spacing: 0
                    }
                }
            ]

            // CPU Metric Card
            ResourceCard {
                visible: root.cardType !== "" ? (root.cardType === "cpu") : MatusConfig.backgroundWidgets.resources.showCpu
                title: "CPU"
                headerMetric: MatusResourceService.cpuTemp > 0 ? MatusResourceService.cpuTemp + "°C" : "CPU"
                subtitle: MatusResourceService.cpuTemp > 0 ? "CPU • " + MatusResourceService.cpuTemp + "°C" : "Processor Load"
                iconName: "memory"
                shapePreset: "Gem"
                shapePool: [MaterialShape.Shape.Gem, MaterialShape.Shape.Sunny, MaterialShape.Shape.PuffyDiamond, MaterialShape.Shape.Diamond, MaterialShape.Shape.Cookie6Sided]
                valuePercent: MatusResourceService.cpuUsage
                isWarning: root.cpuWarning
                accentColor: Theming.primary
                accentOn: Theming.primaryOn
                containerColor: Theming.primaryContainer
            }

            // RAM Metric Card
            ResourceCard {
                visible: root.cardType !== "" ? (root.cardType === "ram") : MatusConfig.backgroundWidgets.resources.showRam
                title: "RAM"
                headerMetric: (MatusResourceService.memUsedMb / 1024).toFixed(1) + " GB"
                subtitle: root.getMemorySubtitle()
                iconName: "memory_alt"
                shapePreset: "Cookie4Sided"
                shapePool: [MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.PuffyDiamond, MaterialShape.Shape.Gem]
                valuePercent: MatusResourceService.memUsage
                isWarning: root.memWarning
                accentColor: Theming.secondary
                accentOn: Theming.secondaryOn
                containerColor: Theming.secondaryContainer
            }

            // GPU Metric Card
            ResourceCard {
                visible: root.cardType !== "" ? (root.cardType === "gpu") : MatusConfig.backgroundWidgets.resources.showGpu
                title: "GPU"
                headerMetric: MatusGpuService.gpuTemp > 0 ? MatusGpuService.gpuTemp + "°C" : (MatusGpuService.gpuAvailable ? "GPU" : "N/A")
                subtitle: root.getGpuSubtitle()
                iconName: "developer_board"
                shapePreset: "Slanted"
                shapePool: [MaterialShape.Shape.Slanted, MaterialShape.Shape.Diamond, MaterialShape.Shape.Gem, MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Cookie6Sided]
                valuePercent: MatusGpuService.gpuUsage
                isWarning: root.gpuWarning
                accentColor: Theming.tertiary
                accentOn: Theming.tertiaryOn
                containerColor: Theming.tertiaryContainer
            }

            // Storage / Disk Metric Card
            ResourceCard {
                visible: root.cardType !== "" ? (root.cardType === "disk") : MatusConfig.backgroundWidgets.resources.showDisk
                title: "Disk"
                headerMetric: MatusResourceService.diskTotalGb >= 900 ? (MatusResourceService.diskTotalGb / 1024).toFixed(1) + " TB" : Math.round(MatusResourceService.diskTotalGb) + " GB"
                subtitle: root.getDiskSubtitle()
                iconName: "storage"
                shapePreset: "Cookie6Sided"
                shapePool: [MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.Diamond, MaterialShape.Shape.Gem]
                valuePercent: MatusResourceService.diskUsage
                isWarning: MatusResourceService.diskUsage >= 90
                accentColor: Theming.tertiary
                accentOn: Theming.tertiaryOn
                containerColor: Theming.tertiaryContainer
            }

            // Battery / Power Metric Card
            ResourceCard {
                id: batteryCard

                visible: root.cardType !== "" ? (root.cardType === "battery") : MatusConfig.backgroundWidgets.resources.showBattery
                title: "Battery"
                headerMetric: "100%"
                subtitle: "Battery"
                iconName: "battery_full"
                shapePreset: "Pill"
                shapePool: [MaterialShape.Shape.Pill, MaterialShape.Shape.Sunny, MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Gem]
                valuePercent: 100
                isWarning: false
                accentColor: Theming.primary
                accentOn: Theming.primaryOn
                containerColor: Theming.primaryContainer
                state: !MatusBatteryService.isPresent ? "ac" : (MatusBatteryService.isCharging ? "charging" : "battery")

                states: [
                    State {
                        name: "ac"

                        PropertyChanges {
                            target: batteryCard
                            title: "Power"
                            headerMetric: "AC"
                            subtitle: "AC Power (Desktop)"
                            iconName: "power"
                            valuePercent: 100
                            isWarning: false
                        }
                    },
                    State {
                        name: "charging"

                        PropertyChanges {
                            target: batteryCard
                            title: "Battery"
                            headerMetric: "CHG"
                            subtitle: "Charging"
                            iconName: "battery_charging_full"
                            valuePercent: MatusBatteryService.percentage
                            isWarning: false
                        }
                    },
                    State {
                        name: "battery"

                        PropertyChanges {
                            target: batteryCard
                            title: "Battery"
                            headerMetric: MatusBatteryService.percentage + "%"
                            subtitle: root.getBatterySubtitle()
                            iconName: MatusBatteryService.percentage <= 20 ? "battery_alert" : (MatusBatteryService.percentage <= 50 ? "battery_4_bar" : "battery_full")
                            valuePercent: MatusBatteryService.percentage
                            isWarning: MatusBatteryService.percentage <= 15
                        }
                    }
                ]
            }
        }
    }

    // Resource metric card with wave/linear/shape modes
    component ResourceCard: Item {
        id: card

        property string title: ""
        property string headerMetric: ""
        property string subtitle: ""
        property string iconName: ""
        property string shapePreset: "Circle"
        property var shapePool: []
        property real valuePercent: 0
        property bool isWarning: false
        property color accentColor: Theming.primary
        property color accentOn: Theming.primaryOn
        property color containerColor: Theming.primaryContainer

        readonly property real targetFill: Math.max(0.04, Math.min(0.98, card.valuePercent / 100))
        property real fillLevel: targetFill
        readonly property real cornerRadius: root.cornerRadius
        readonly property real badgeSize: 28
        readonly property real iconSize: 15
        readonly property real targetAmplitude: root.isWaveMode ? 4 : 0
        property real currentAmplitude: targetAmplitude

        // Style state properties (driven by State machine)
        property color activeWaveColor: card.accentColor
        property color activeOnColor: card.accentOn
        property color activeCardBg: root.cardBgFor(card.containerColor)
        property color cardBorderColor: Theming.withAlpha(card.accentColor, 0.18)

        readonly property color containerOnColor: {
            if (card.isWarning)
                return Theming.errorContainerOn
            if (card.containerColor === Theming.secondaryContainer)
                return Theming.secondaryContainerOn
            if (card.containerColor === Theming.tertiaryContainer)
                return Theming.tertiaryContainerOn
            return Theming.primaryContainerOn
        }

        // Material-aligned typography ink & badge tokens
        readonly property color dryOnColor: root.dryInkFor(card.containerOnColor)
        readonly property color dryBadgeFill: root.dryBadgeFillFor(card.activeWaveColor)
        readonly property color dryBadgeIcon: root.dryBadgeIconFor(card.activeOnColor, card.activeWaveColor)

        // Shape morphing pool index & rotation
        readonly property int targetPoolIndex: {
            if (!card.shapePool || card.shapePool.length === 0)
                return 0
            var binSize = 100 / card.shapePool.length
            var rawIdx = Math.floor(Math.abs(card.valuePercent) / Math.max(1, binSize))
            return Math.max(0, Math.min(card.shapePool.length - 1, rawIdx))
        }
        property int currentPoolIndex: targetPoolIndex
        property real shapeRotationAngle: 0
        readonly property int currentShapePresetInt: getShapeFromPool(card.currentPoolIndex)

        function getShapeFromPool(idx) {
            if (card.shapePool && card.shapePool.length > 0) {
                var safeIdx = Math.max(0, Math.min(card.shapePool.length - 1, idx))
                return card.shapePool[safeIdx]
            }
            return MaterialShape.Shape.Circle
        }

        onTargetPoolIndexChanged: {
            if (card.currentPoolIndex !== card.targetPoolIndex) {
                card.currentPoolIndex = card.targetPoolIndex
                if (root.isShapeMode) {
                    card.shapeRotationAngle = (card.shapeRotationAngle === 0) ? 16 : ((card.shapeRotationAngle > 0) ? -16 : 0)
                }
            }
        }

        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        width: implicitWidth
        height: implicitHeight
        state: card.isWarning ? "warning" : "normal"

        states: [
            State {
                name: "normal"

                PropertyChanges {
                    target: card
                    activeWaveColor: card.accentColor
                    activeOnColor: card.accentOn
                    activeCardBg: root.cardBgFor(card.containerColor)
                    cardBorderColor: Theming.withAlpha(card.accentColor, 0.18)
                }
            },
            State {
                name: "warning"

                PropertyChanges {
                    target: card
                    activeWaveColor: Theming.error
                    activeOnColor: Theming.errorOn
                    activeCardBg: root.warningCardBg
                    cardBorderColor: Theming.withAlpha(Theming.error, 0.18)
                }
            }
        ]

        // Smooth spatial gliding and morphing when orientation changes (vertical <-> horizontal)
        Behavior on x {
            enabled: root.animationsReady && root.cardType === ""

            NumberAnimation {
                duration: MatusMotion.durationDefaultSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        Behavior on y {
            enabled: root.animationsReady && root.cardType === ""

            NumberAnimation {
                duration: MatusMotion.durationDefaultSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        Behavior on width {
            enabled: root.animationsReady && root.cardType === ""

            NumberAnimation {
                duration: MatusMotion.durationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        Behavior on height {
            enabled: root.animationsReady && root.cardType === ""

            NumberAnimation {
                duration: MatusMotion.durationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        // Smooth wave height transition on resource value updates
        Behavior on fillLevel {
            NumberAnimation {
                duration: MatusMotion.scaledMs(450)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardDecel
            }
        }

        // Smooth wave amplitude transition when toggling between Wave and Linear modes
        Behavior on currentAmplitude {
            NumberAnimation {
                duration: MatusMotion.scaledMs(350)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardDecel
            }
        }

        // Blur mode: real-time bokeh dither blur
        Loader {
            active: root.isBlur
            anchors.fill: parent

            sourceComponent: Component {
                MatusDitherBlur {
                    anchors.fill: parent
                    cornerRadius: card.cornerRadius
                    canvasX: root.visualCanvasX + card.x * root.effectiveScale
                    canvasY: root.visualCanvasY + card.y * root.effectiveScale
                    screenWidth: root.screenWidth
                    screenHeight: root.screenHeight
                    visualScale: root.effectiveScale
                }
            }
        }

        // Base container surface (hairline border for glass only; zero borders for material and blur)
        Rectangle {
            anchors.fill: parent
            radius: card.cornerRadius
            color: card.activeCardBg
            border.width: root.cardBorderWidth
            border.color: card.cardBorderColor

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on border.color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Integrated bottom-left M3 shape blob (active in Shape mode, clipped to card corners)
        ClippingRectangle {
            visible: root.isShapeMode
            anchors.fill: parent
            radius: card.cornerRadius
            color: "transparent"

            MaterialShape {
                id: bgShape

                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: -20
                anchors.bottomMargin: -20
                implicitSize: Math.round(70 + 96 * card.fillLevel)
                shape: card.currentShapePresetInt
                color: card.isWarning ? Theming.withAlpha(Theming.error, 0.35 + 0.35 * card.fillLevel) : Theming.withAlpha(card.accentColor, 0.22 + 0.45 * card.fillLevel)
                transform: Rotation {
                    origin.x: bgShape.width / 2
                    origin.y: bgShape.height / 2
                    angle: card.shapeRotationAngle

                    Behavior on angle {
                        NumberAnimation {
                            duration: MatusMotion.scaledMs(600)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveEmphasizedDecel
                        }
                    }
                }

                Behavior on implicitSize {
                    NumberAnimation {
                        duration: MatusMotion.scaledMs(500)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandardDecel
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Live GPU-accelerated liquid wave fill (single shader pass, rounded-rect SDF masked, active in Wave & Linear modes)
        ShaderEffect {
            property real itemWidth: width
            property real itemHeight: height
            property real fill: card.fillLevel
            property real phase: root.phase
            property real amplitude: card.currentAmplitude
            property real cornerRadius: card.cornerRadius
            property color colorWave: card.activeWaveColor

            visible: !root.isShapeMode
            anchors.fill: parent
            blending: true
            fragmentShader: Qt.resolvedUrl("../../../../Shaders/qsb/liquidband.frag.qsb")

            onStatusChanged: {
                if (status === ShaderEffect.Error)
                    MatusLogger.error("ResCard", "ResourceCard shader error: " + log)
            }
        }

        // Dry / unsubmerged content layer (standardized from Material style)
        Item {
            id: dryContent

            anchors.fill: parent
            anchors.margins: 14

            // Top Header: Shape Badge
            Item {
                id: dryBadge

                anchors.left: parent.left
                anchors.top: parent.top
                width: card.badgeSize
                height: card.badgeSize

                MaterialShape {
                    anchors.fill: parent
                    shapeString: card.shapePreset
                    color: card.dryBadgeFill

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: card.iconName
                    font.pixelSize: card.iconSize
                    fill: 1
                    color: card.dryBadgeIcon

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }

            // Top Header: Title
            MatusText {
                anchors.left: dryBadge.right
                anchors.leftMargin: Theming.spacingSm
                anchors.verticalCenter: dryBadge.verticalCenter
                text: card.title
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.DemiBold
                color: card.dryOnColor
            }

            // Top Header: Secondary Metric
            MatusText {
                anchors.right: parent.right
                anchors.verticalCenter: dryBadge.verticalCenter
                text: card.headerMetric
                size: Theming.fontSizeSmallest
                weight: MatusText.Weight.Medium
                color: Theming.withAlpha(card.dryOnColor, 0.70)
            }

            // Big Percentage Value (Material-standardized DemiBold)
            MatusText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: drySubtitle.top
                anchors.bottomMargin: 2
                text: Math.round(card.valuePercent) + "%"
                size: Theming.fontSizeDisplay
                weight: MatusText.Weight.DemiBold
                color: card.dryOnColor
            }

            // Subtitle
            MatusText {
                id: drySubtitle

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                text: card.subtitle
                size: Theming.fontSizeSmaller
                weight: MatusText.Weight.Medium
                color: Theming.withAlpha(card.dryOnColor, 0.65)
                elide: Text.ElideRight
            }
        }

        // Submerged content layer (clipped to liquid level, active in Wave & Linear modes for AAA contrast)
        Item {
            id: liquidClip

            visible: !root.isShapeMode
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            height: Math.round(card.height * card.fillLevel)

            Item {
                y: liquidClip.height - card.height
                width: card.width
                height: card.height

                Item {
                    anchors.fill: parent
                    anchors.margins: 14

                    // Top Header (Submerged): Shape Badge
                    Item {
                        id: submergedBadge

                        anchors.left: parent.left
                        anchors.top: parent.top
                        width: card.badgeSize
                        height: card.badgeSize

                        MaterialShape {
                            anchors.fill: parent
                            shapeString: card.shapePreset
                            color: Theming.withAlpha(card.activeOnColor, 0.25)
                        }

                        MatusIcon {
                            anchors.centerIn: parent
                            text: card.iconName
                            font.pixelSize: card.iconSize
                            fill: 1
                            color: card.activeOnColor
                        }
                    }

                    // Top Header (Submerged): Title
                    MatusText {
                        anchors.left: submergedBadge.right
                        anchors.leftMargin: Theming.spacingSm
                        anchors.verticalCenter: submergedBadge.verticalCenter
                        text: card.title
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.DemiBold
                        color: card.activeOnColor
                    }

                    // Top Header (Submerged): Secondary Metric
                    MatusText {
                        anchors.right: parent.right
                        anchors.verticalCenter: submergedBadge.verticalCenter
                        text: card.headerMetric
                        size: Theming.fontSizeSmallest
                        weight: MatusText.Weight.Medium
                        color: Theming.withAlpha(card.activeOnColor, 0.85)
                    }

                    // Big Percentage Value (Submerged)
                    MatusText {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: submergedSubtitle.top
                        anchors.bottomMargin: 2
                        text: Math.round(card.valuePercent) + "%"
                        size: Theming.fontSizeDisplay
                        weight: MatusText.Weight.DemiBold
                        color: card.activeOnColor
                    }

                    // Subtitle (Submerged)
                    MatusText {
                        id: submergedSubtitle

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        text: card.subtitle
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                        color: Theming.withAlpha(card.activeOnColor, 0.80)
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

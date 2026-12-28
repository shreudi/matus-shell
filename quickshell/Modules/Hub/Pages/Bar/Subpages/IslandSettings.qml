pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Bar.Components

HubPageBase {
    id: root

    property string expandedSection: ""

    readonly property bool islandSupported: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right" || MatusConfig.bar.mode === "transparent" || (MatusConfig.bar.mode === "float" && MatusConfig.bar.floatStyle === "isolated") || (MatusConfig.bar.mode === "connected" && MatusConfig.bar.connectedShape === "isolated")
    readonly property bool isBarConnected: MatusConfig.bar.mode === "connected"
    // Glance options only make sense while the glance sits in the idle layout
    readonly property bool hasClock: MatusConfig.bar.island.layout.indexOf("clock") >= 0
    readonly property bool hasWeather: MatusConfig.bar.island.layout.indexOf("weather") >= 0
    readonly property bool hasNetwork: MatusConfig.bar.island.layout.indexOf("network") >= 0
    readonly property bool hasBattery: MatusConfig.bar.island.layout.indexOf("battery") >= 0
    readonly property bool clockShowDateVisible: root.hasClock && MatusConfig.bar.island.clock.style !== "pixel"
    readonly property bool clockPillSideVisible: root.hasClock && MatusConfig.bar.island.clock.style === "material"
    readonly property bool hasVisibleClockOptions: root.clockShowDateVisible || root.clockPillSideVisible
    readonly property bool hasGlanceOptions: root.hasVisibleClockOptions || root.hasWeather || root.hasNetwork || root.hasBattery

    function resetDropdowns() {
        root.expandedSection = ""
    }

    title: "Dynamic Island"
    isSubPage: true

    // General
    HubSectionHeader {
        first: true
        text: "General"
    }

    MatusToggleRow {
        iconName: "pill"
        title: "Enable Dynamic Island"
        subtitle: !root.islandSupported ? "Only supported on Isolated and Transparent bar styles" : MatusConfig.bar.island.enabled ? ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? "Dynamic Island (replaces Dashboard)" : "Replaces the bar middle section with Dynamic Island") : "Disabled (middle section is shown)"
        active: root.islandSupported && MatusConfig.bar.island.enabled
        checked: MatusConfig.bar.island.enabled
        interactive: root.islandSupported
        configKey: "bar.island.enabled"
    }

    MatusConnectedRow {
        visible: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"
        interactive: false
        iconName: "keyboard_capslock"
        title: "Auto-hide island"
        active: MatusConfig.bar.island.autoHide !== "off"
        subtitle: MatusConfig.bar.island.autoHide === "smart" ? "Hide when windows are on screen" : MatusConfig.bar.island.autoHide === "always" ? "Always hide when not in use" : "Disabled"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Off", "Always", "Smart"]
                currentIndex: MatusConfig.bar.island.autoHide === "smart" ? 2 : MatusConfig.bar.island.autoHide === "always" ? 1 : 0
                onSelected: function (index) {
                    const mode = index === 0 ? "off" : index === 1 ? "always" : "smart"
                    MatusConfig.bar.island.autoHide = mode
                    MatusLogger.log("Set", "Island auto-hide: " + mode)
                }
            }
        ]
    }

    // Shape & Style
    HubSectionHeader {
        text: "Shape & Style"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "dock_to_bottom"
        title: "Island style"
        active: true
        subtitle: root.isBarConnected ? "Notch fused into connected bar mode" : (MatusConfig.bar.islandStyle === "notch" ? "Notch pin to top" : "Floating pill")

        rightChildren: [
            MatusConnectedButton {
                enabled: !root.isBarConnected
                mode: MatusConnectedButton.Mode.TextOnly
                model: root.isBarConnected ? ["Notch"] : ["Pill", "Notch"]
                currentIndex: root.isBarConnected ? 0 : (MatusConfig.bar.islandStyle === "notch" ? 1 : 0)
                onSelected: function (index) {
                    if (!root.isBarConnected) {
                        const style = index === 1 ? "notch" : "pill"
                        MatusConfig.bar.islandStyle = style
                        MatusLogger.log("Set", "Bar island style: " + style)
                    }
                }
            }
        ]
    }

    IslandIllustrator {
        Layout.fillWidth: true
        implicitHeight: Math.round(260 * Theming.paddingMultiplier)
        tone: root.tone
    }

    MatusStepperRow {
        visible: root.isBarConnected || MatusConfig.bar.islandStyle === "notch"
        title: "Round corner size"
        subtitle: "Island notch rounding, independent of the connected frame"
        iconName: "rounded_corner"
        value: MatusConfig.bar.island.roundCornerSize
        from: 0
        to: 40
        stepSize: 2
        suffix: " px"
        onValueModified: function (newValue) {
            MatusConfig.bar.island.roundCornerSize = newValue
            MatusLogger.log("Set", "Island round corner size: " + newValue + "px")
        }
    }

    MatusStepperRow {
        visible: root.islandSupported && !root.isBarConnected && MatusConfig.bar.islandStyle !== "notch"
        title: "Edge margin"
        subtitle: "Gap between the island and its screen edge"
        iconName: "swap_vert"
        configKey: "bar.island.edgeMargin"
        defaultValue: 12
        value: MatusConfig.bar.island.edgeMargin
        from: 0
        to: 100
        stepSize: 2
        suffix: " px"
    }

    MatusStepperRow {
        title: "Island height"
        subtitle: "Height of the dynamic island"
        iconName: "height"
        configKey: "bar.island.height"
        defaultValue: 40
        value: MatusConfig.bar.island.height
        from: 20
        to: 60
        stepSize: 2
        suffix: " px"
    }

    MatusToggleRow {
        visible: !root.isBarConnected
        iconName: "lens_blur"
        title: "Allow transparency"
        checked: MatusConfig.bar.island.transparent
        active: MatusConfig.bar.island.transparent
        subtitle: MatusConfig.bar.island.transparent ? "Island will be transparent and blurred when blur is enabled" : "Island will be opaque"
        configKey: "bar.island.transparent"
    }

    MatusConnectedRow {
        interactive: false
        iconName: "view_week"
        title: "Group style"
        active: true
        subtitle: MatusConfig.bar.island.groupStyle === "segmented" ? "Neighbouring glances fuse, ChromeOS style" : MatusConfig.bar.island.groupStyle === "none" ? "No glance backgrounds" : "Each glance gets its own floating pill"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Pills", "Segmented", "None"]
                currentIndex: MatusConfig.bar.island.groupStyle === "segmented" ? 1 : MatusConfig.bar.island.groupStyle === "none" ? 2 : 0
                onSelected: function (index) {
                    const style = index === 1 ? "segmented" : index === 2 ? "none" : "pills"
                    MatusConfig.bar.island.groupStyle = style
                    MatusLogger.log("Set", "Island group style: " + style)
                }
            }
        ]
    }

    // Idle layout — glance picker + ordering, BarHome-style
    HubSectionHeader {
        text: "Idle Layout"
    }

    BarSectionLayout {
        sectionTitle: "Idle Row"
        layout: MatusConfig.bar.island.layout
        availableWidgets: IslandGlanceRegistry.getAvailableWidgets(MatusConfig.bar.island.layout)
        registry: IslandGlanceRegistry
        expandedSection: root.expandedSection
        hubState: root.hubState
        allowCenterPin: true
        centeredWidget: MatusConfig.bar.island.centeredWidget
        onCenterPinChanged: function (id) {
            MatusConfig.bar.island.centeredWidget = id
            MatusLogger.log("Set", "Island centered widget: " + (id || "none"))
        }
        onToggleRequest: root.expandedSection = root.expandedSection === "Idle Row" ? "" : "Idle Row"
        onUpdate: function (list) {
            MatusConfig.bar.island.layout = list
            MatusLogger.log("Set", "Island idle layout: " + list.join(", "))
        }
    }

    // Per-glance options
    HubSectionHeader {
        visible: root.hasGlanceOptions
        text: "Idle Glance Options"
    }

    // Clock options
    MatusToggleRow {
        visible: root.clockShowDateVisible
        iconName: "date_range"
        title: "Show date in clock"
        active: MatusConfig.bar.island.clock.showDate
        subtitle: MatusConfig.bar.island.clock.showDate ? "Date shown before the time" : "Time only"
        checked: MatusConfig.bar.island.clock.showDate
        configKey: "bar.island.clock.showDate"
    }

    MatusConnectedRow {
        visible: root.clockPillSideVisible
        interactive: false
        iconName: "swap_horiz"
        title: "Time pill side"
        active: true
        subtitle: MatusConfig.bar.island.clock.pillSide === "left" ? "Time pill on the left of the date" : "Time pill on the right of the date"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Left", "Right"]
                currentIndex: MatusConfig.bar.island.clock.pillSide === "left" ? 0 : 1
                onSelected: function (index) {
                    const side = index === 0 ? "left" : "right"
                    MatusConfig.bar.island.clock.pillSide = side
                    MatusLogger.log("Set", "Island clock pill side: " + side)
                }
            }
        ]
    }

    // Weather options
    MatusConnectedRow {
        visible: root.hasWeather
        first: root.weatherFirst
        last: false
        interactive: false
        iconName: "swap_horiz"
        title: "Weather icon side"
        active: true
        subtitle: MatusConfig.bar.island.weather.iconSide === "right" ? "Icon on the right of the temperature" : "Icon on the left of the temperature"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["Left", "Right"]
                currentIndex: MatusConfig.bar.island.weather.iconSide === "right" ? 1 : 0
                onSelected: function (index) {
                    const side = index === 1 ? "right" : "left"
                    MatusConfig.bar.island.weather.iconSide = side
                    MatusLogger.log("Set", "Island weather icon side: " + side)
                }
            }
        ]
    }

    MatusToggleRow {
        visible: root.hasWeather
        first: false
        last: root.weatherLast
        iconName: "visibility"
        title: "Show weather icon"
        active: MatusConfig.bar.island.weather.showIcon
        subtitle: MatusConfig.bar.island.weather.showIcon ? "Icon shown beside the temperature" : "Temperature only"
        checked: MatusConfig.bar.island.weather.showIcon
        onToggled: {
            MatusConfig.bar.island.weather.showIcon = !MatusConfig.bar.island.weather.showIcon
            MatusLogger.log("Set", "Island weather icon: " + MatusConfig.bar.island.weather.showIcon)
        }
    }

    // Network options
    MatusConnectedRow {
        visible: root.hasNetwork
        interactive: false
        iconName: "stacked_bar_chart"
        title: "Network bar scale"
        active: true
        subtitle: MatusConfig.bar.island.network.bars === 4 ? "4-bar Android cell glyph" : "5-bar Android cell glyph"

        rightChildren: [
            MatusConnectedButton {
                mode: MatusConnectedButton.Mode.TextOnly
                model: ["5 Bars", "4 Bars"]
                currentIndex: MatusConfig.bar.island.network.bars === 4 ? 1 : 0
                onSelected: function (index) {
                    const bars = index === 1 ? 4 : 5
                    MatusConfig.bar.island.network.bars = bars
                    MatusLogger.log("Set", "Island network bars: " + bars)
                }
            }
        ]
    }

    // Battery options
    MatusToggleRow {
        visible: root.hasBattery
        iconName: "percent"
        title: "Show percentage"
        active: MatusConfig.bar.island.battery.showPercentage
        subtitle: MatusConfig.bar.island.battery.showPercentage ? "Display battery charge level text" : "Battery gauge only"
        checked: MatusConfig.bar.island.battery.showPercentage
        configKey: "bar.island.battery.showPercentage"
    }

    // Bubbles
    HubSectionHeader {
        text: "Bubbles"
    }

    MatusToggleRow {
        iconName: "bubble_chart"
        title: "Island bubbles"
        active: MatusConfig.bar.island.bubblesEnabled
        subtitle: MatusConfig.bar.island.bubblesEnabled ? "Floating circular widgets flanking the Dynamic Island" : "Show optional circular widgets beside the Dynamic Island"
        checked: MatusConfig.bar.island.bubblesEnabled
        configKey: "bar.island.bubblesEnabled"
        onCheckedChanged: {
            if (!checked && (root.expandedSection === "Left Bubbles" || root.expandedSection === "Right Bubbles"))
                root.expandedSection = ""
        }
    }

    BarSectionLayout {
        visible: MatusConfig.bar.island.bubblesEnabled
        sectionTitle: "Left Bubbles"
        layout: MatusConfig.bar.island.leftBubbles
        availableWidgets: IslandBubbleRegistry.getAvailableWidgets(MatusConfig.bar.island.leftBubbles)
        registry: IslandBubbleRegistry
        expandedSection: root.expandedSection
        hubState: root.hubState
        maxWidgets: IslandBubbleRegistry.maxPerSide
        itemLabel: "bubble"
        itemLabelPlural: "bubbles"
        headerIcon: "bubble_chart"
        showReorderButtons: true
        onToggleRequest: root.expandedSection = root.expandedSection === "Left Bubbles" ? "" : "Left Bubbles"
        onUpdate: function (list) {
            MatusConfig.bar.island.leftBubbles = list
            MatusLogger.log("Set", "Island left bubbles: " + list.join(", "))
        }
    }

    BarSectionLayout {
        visible: MatusConfig.bar.island.bubblesEnabled
        sectionTitle: "Right Bubbles"
        layout: MatusConfig.bar.island.rightBubbles
        availableWidgets: IslandBubbleRegistry.getAvailableWidgets(MatusConfig.bar.island.rightBubbles)
        registry: IslandBubbleRegistry
        expandedSection: root.expandedSection
        hubState: root.hubState
        maxWidgets: IslandBubbleRegistry.maxPerSide
        itemLabel: "bubble"
        itemLabelPlural: "bubbles"
        headerIcon: "bubble_chart"
        showReorderButtons: true
        onToggleRequest: root.expandedSection = root.expandedSection === "Right Bubbles" ? "" : "Right Bubbles"
        onUpdate: function (list) {
            MatusConfig.bar.island.rightBubbles = list
            MatusLogger.log("Set", "Island right bubbles: " + list.join(", "))
        }
    }

    // Glances & activities
    HubSectionHeader {
        text: "Rest Activities"
    }

    MatusToggleRow {
        iconName: "music_note"
        title: "Media playback"
        active: MatusConfig.bar.island.media
        subtitle: MatusConfig.bar.island.media ? "Show album art and mini visualiser while audio plays" : "Stay in idle state during playback"
        checked: MatusConfig.bar.island.media
        configKey: "bar.island.media"
    }

    MatusToggleRow {
        iconName: "lyrics"
        title: "Show lyrics"
        enabled: MatusConfig.bar.island.media
        active: MatusConfig.bar.island.mediaLyrics
        subtitle: !MatusConfig.bar.island.media ? "Requires media playback to be enabled" : (MatusConfig.bar.island.mediaLyrics ? "Display active lyric line instead of media title" : "Display media title only")
        checked: MatusConfig.bar.island.mediaLyrics
        interactive: MatusConfig.bar.island.media
        configKey: "bar.island.mediaLyrics"
    }

    MatusToggleRow {
        iconName: "volume_up"
        title: "OSD glances"
        active: MatusConfig.bar.island.osd
        subtitle: MatusConfig.bar.island.osd ? "Show volume, brightness, and status glances in the island" : "Standalone OSD windows above the bar"
        checked: MatusConfig.bar.island.osd
        configKey: "bar.island.osd"
    }

    MatusToggleRow {
        iconName: "grid_view"
        title: "Workspace flash"
        active: MatusConfig.bar.island.workspaces
        subtitle: MatusConfig.bar.island.workspaces ? "Show workspace on every switch" : "Workspace switches are silent"
        checked: MatusConfig.bar.island.workspaces
        configKey: "bar.island.workspaces"
    }

    // Expanded State
    HubSectionHeader {
        text: "Expanded Activities"
    }

    MatusToggleRow {
        iconName: "power_settings_new"
        title: "Power menu face"
        active: MatusConfig.bar.island.power
        subtitle: MatusConfig.bar.island.power ? "Session actions expand inside the island" : "Centered power menu modal"
        checked: MatusConfig.bar.island.power
        configKey: "bar.island.power"
    }

    MatusToggleRow {
        iconName: "lock"
        title: "Polkit auth face"
        active: MatusConfig.bar.island.polkit
        subtitle: MatusConfig.bar.island.polkit ? "Authentication prompts expand inside the island" : "Floating authentication window"
        checked: MatusConfig.bar.island.polkit
        configKey: "bar.island.polkit"
    }

    MatusToggleRow {
        iconName: "chat_bubble"
        title: "Notification popups face"
        active: MatusConfig.bar.island.notificationsPopup
        subtitle: MatusConfig.bar.island.notificationsPopup ? "Notification toasts expand inside the island" : "Floating notification toasts window"
        checked: MatusConfig.bar.island.notificationsPopup
        configKey: "bar.island.notificationsPopup"
    }
}

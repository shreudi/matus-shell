pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    property string validationError: ""

    readonly property string _activeSkwdShader: MatusConfig.wallpaper.skwdTransition || "random"
    readonly property var _colourSpec: MatusWallpaperService.skwdTransitionColorSpec(root._activeSkwdShader)
    readonly property string _colourSource: MatusWallpaperService.skwdTransitionColorSource(root._activeSkwdShader)
    readonly property bool _colourModified: MatusWallpaperService.skwdTransitionColorModified(root._activeSkwdShader)

    function validateAndResolveWorkshopPath(rawPath) {
        if (!rawPath || rawPath.trim().length === 0)
            return ""
        var p = rawPath.trim()
        if (p.indexOf("file://") === 0)
            p = p.substring(7)
        p = p.replace(/\/+$/, "")

        var subpath = "steamapps/workshop/content/431960"
        var idx = p.indexOf(subpath)
        if (idx !== -1)
            return p.substring(0, idx + subpath.length)

        if (p.endsWith("steamapps/workshop/content"))
            return p + "/431960"
        if (p.endsWith("steamapps/workshop"))
            return p + "/content/431960"
        if (p.endsWith("steamapps"))
            return p + "/workshop/content/431960"

        return ""
    }

    function pickWorkshopDir() {
        MatusLogger.log("Set", "Opening Wallpaper Engine workshop directory picker")
        MatusYadService.pick({
            "title": "Select Wallpaper Engine Workshop Directory",
            "directory": true,
            "startDir": MatusConfig.wallpaper.weWorkshopDir || MatusWallpaperService.weWorkshopDir || ""
        }, function (path) {
            if (!path || path.length === 0)
                return
            var resolved = validateAndResolveWorkshopPath(path)
            if (!resolved) {
                root.validationError = "Invalid path: must contain steamapps/workshop/content/431960"
                MatusLogger.warn("Set", "Rejected invalid Wallpaper Engine path: " + path)
                MatusNotificationService.sendNotification("warning", "Invalid Workshop Directory", "Directory must contain steamapps/workshop/content/431960", false, "Wallpaper Engine", 4000)
                return
            }

            root.validationError = ""
            MatusConfig.wallpaper.weWorkshopDir = resolved
            MatusLogger.log("Set", "Wallpaper Engine workshop path set: " + resolved)
            MatusWallpaperService.refreshWallpaperEngine(resolved)
        })
    }

    function resetWorkshopDir() {
        root.validationError = ""
        MatusConfig.wallpaper.weWorkshopDir = ""
        MatusLogger.log("Set", "Wallpaper Engine workshop path reset to default")
        MatusWallpaperService.refreshWallpaperEngine("")
    }

    title: "Wallpaper Settings"
    isSubPage: true

    // Hero + master toggle are one fused group (inner radii between them,
    // outer at the ends): subgroup column keeps HubPageBase derivation out
    Column {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // Top Hero Card: Widescreen Wallpaper Banner with Quick Chips & Format Badge
        ClippingRectangle {
            id: heroBanner

            width: parent.width
            height: Math.round(180 * Theming.paddingMultiplier)
            topLeftRadius: Theming.radiusLg
            topRightRadius: Theming.radiusLg
            bottomLeftRadius: Theming.radiusSm
            bottomRightRadius: Theming.radiusSm
            color: root.tone ? root.tone.row : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

            // Wallpaper visual
            MatusWallVisual {
                anchors.fill: parent
                poster: true
                decodeSize: Qt.size(Math.round(Math.max(width, 1) * Screen.devicePixelRatio), Math.round(Math.max(height, 1) * Screen.devicePixelRatio))
                path: MatusConfig.wallpaper.enabled ? (MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()) : ""
                opacity: MatusConfig.wallpaper.enabled ? 1.0 : 0.0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }
            }

            // Darkening scrim
            Rectangle {
                anchors.fill: parent
                color: Theming.scrim
                opacity: MatusConfig.wallpaper.enabled ? 0.32 : 0.0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }
            }

            // Disabled placeholder watermark when wallpaper manager is disabled
            ColumnLayout {
                anchors.centerIn: parent
                visible: !MatusConfig.wallpaper.enabled
                opacity: !MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                spacing: Theming.spacingSm
                z: 2

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }

                MaterialWatermark {
                    Layout.alignment: Qt.AlignHCenter
                    color: Theming.withAlpha(root.tone ? root.tone.on : Theming.surfaceVariantOn, 0.16)
                }

                MatusText {
                    text: "Wallpaper manager is disabled"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: root.tone ? root.tone.on : Theming.surfaceVariantOn
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Top Row: Interactive Quick-Chips
            Flow {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                spacing: Math.round(8 * Theming.spacingMultiplier)
                opacity: MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }

                // Parallax Toggle Chip
                MatusChip {
                    tone: root.tone
                    showIcon: false
                    textAlignment: Text.AlignHCenter
                    text: active ? "Parallax On" : "Parallax Off"
                    active: MatusConfig.wallpaper.parallaxEnabled
                    customColor: active ? null : (root.tone ? root.tone.cont : Theming.primaryContainer)
                    customTextColor: active ? null : (root.tone ? root.tone.on : Theming.primaryContainerOn)
                    onClicked: {
                        MatusConfig.wallpaper.parallaxEnabled = !MatusConfig.wallpaper.parallaxEnabled
                        MatusLogger.log("Set", "Wallpaper parallax toggle: " + MatusConfig.wallpaper.parallaxEnabled)
                    }
                }

                // Wallpaper Manager Engine Chip
                MatusChip {
                    tone: root.tone
                    showIcon: false
                    textAlignment: Text.AlignHCenter
                    text: "Wallpaper manager: " + (MatusConfig.wallpaper.parallaxEnabled ? "Quickshell" : "skwd")
                    clickable: false
                    customColor: root.tone ? root.tone.cont : Theming.primaryContainer
                    customTextColor: root.tone ? root.tone.on : Theming.primaryContainerOn
                }

                // Live Preview Toggle Chip
                MatusChip {
                    tone: root.tone
                    showIcon: false
                    textAlignment: Text.AlignHCenter
                    text: active ? "Live Preview" : "Live Preview Off"
                    active: MatusConfig.wallpaper.livePreview
                    customColor: active ? null : (root.tone ? root.tone.cont : Theming.primaryContainer)
                    customTextColor: active ? null : (root.tone ? root.tone.on : Theming.primaryContainerOn)
                    onClicked: {
                        MatusConfig.wallpaper.livePreview = !MatusConfig.wallpaper.livePreview
                        MatusLogger.log("Set", "Wallpaper live preview toggle: " + MatusConfig.wallpaper.livePreview)
                    }
                }

                // Transition Mode Chip
                MatusChip {
                    tone: root.tone
                    showIcon: false
                    textAlignment: Text.AlignHCenter
                    text: "Transition: " + (MatusConfig.wallpaper.parallaxEnabled ? (MatusConfig.wallpaper.transition || "fade") : (MatusConfig.wallpaper.skwdTransition || "random"))
                    clickable: false
                    customColor: root.tone ? root.tone.cont : Theming.primaryContainer
                    customTextColor: root.tone ? root.tone.on : Theming.primaryContainerOn
                }
            }

            // Bottom Left: Active Wallpaper Filename & Format Badge
            RowLayout {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                spacing: Math.round(8 * Theming.spacingMultiplier)
                opacity: MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }

                Rectangle {
                    height: Math.round(26 * Theming.paddingMultiplier)
                    width: nameRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: root.tone ? root.tone.cont : Theming.primaryContainer

                    RowLayout {
                        id: nameRow

                        anchors.centerIn: parent
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        MatusText {
                            text: {
                                var p = MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()
                                var filename = p.substring(p.lastIndexOf("/") + 1)
                                return filename.length > 28 ? filename.substring(0, 25) + "..." : filename
                            }
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.DemiBold
                            color: root.tone ? root.tone.on : Theming.primaryContainerOn
                        }

                        // Format Badge
                        Rectangle {
                            height: Math.round(16 * Theming.paddingMultiplier)
                            width: fmtText.implicitWidth + Math.round(8 * Theming.paddingMultiplier)
                            radius: height / 2
                            color: root.tone ? root.tone.acc : Theming.primary

                            MatusText {
                                id: fmtText

                                anchors.centerIn: parent
                                text: {
                                    var clean = MatusWallpaperService.cleanPath(MatusWallpaperService.currentPath)
                                    if (MatusWallpaperService.isWallpaperEngine(clean))
                                        return "WE"
                                    if (MatusWallpaperService.isAnimated(clean))
                                        return "VIDEO"
                                    return "IMAGE"
                                }
                                size: Theming.fontSizeSmallest
                                weight: MatusText.Weight.Bold
                                color: root.tone ? root.tone.accOn : Theming.primaryOn
                            }
                        }
                    }
                }
            }

            // Bottom Right: Change Wallpaper Action Button
            MatusButton {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                text: "Change wallpaper"
                iconName: "image"
                size: MatusButton.Size.S
                active: true
                customColor: root.tone ? root.tone.acc : Theming.primary
                customTextColor: root.tone ? root.tone.accOn : Theming.primaryOn
                enabled: MatusConfig.wallpaper.enabled && !MatusGamemodeService.isLocked("wallpaper")
                opacity: MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                visible: opacity > 0
                onClicked: root.hubState.openWallpaperPicker()

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }
            }
        }

        // Master Toggle
        MatusToggleRow {
            configKey: "wallpaper.enabled"
            first: false
            last: true
            iconName: "wallpaper"
            title: "Wallpaper manager"
            subtitle: !enabled ? "Unavailable while Game Mode disables wallpaper" : "Manage wallpapers, parallax and background layers from Matushell"
            enabled: !MatusGamemodeService.isLocked("wallpaper")
            active: MatusConfig.wallpaper.enabled
            checked: MatusConfig.wallpaper.enabled
        }
    }

    // Section 1: Parallax & Motion
    HubSectionHeader {
        text: "Parallax & Motion"
    }

    // Parallax Master Toggle Row
    MatusToggleRow {
        configKey: "wallpaper.parallaxEnabled"
        iconName: "transition_slide"
        title: "Wallpaper parallax (Static images only)"
        subtitle: "Subtly shift wallpaper across workspaces and towards open panels"
        enabled: MatusConfig.wallpaper.enabled
        active: MatusConfig.wallpaper.parallaxEnabled
        checked: MatusConfig.wallpaper.parallaxEnabled
    }

    // Parallax Interactive Illustrator
    HubParallaxIllustrator {
        tone: root.tone
        enabled: MatusConfig.wallpaper.enabled && MatusConfig.wallpaper.parallaxEnabled
        pageShown: root.revealActive
        opacity: enabled ? 1.0 : Theming.opacityDisabled

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }
    }

    // Panel Parallax Toggle
    MatusToggleRow {
        visible: MatusConfig.wallpaper.parallaxEnabled
        enabled: MatusConfig.wallpaper.enabled
        configKey: "wallpaper.parallaxPanel"
        iconName: "web_asset"
        title: "Panel parallax"
        subtitle: "Shift the wallpaper toward open panels, sidebar, and the expanded island"
        active: MatusConfig.wallpaper.parallaxPanel
        checked: MatusConfig.wallpaper.parallaxPanel
    }

    // Launcher Zoom Toggle
    MatusToggleRow {
        visible: MatusConfig.wallpaper.parallaxEnabled
        enabled: MatusConfig.wallpaper.enabled
        configKey: "wallpaper.launcherZoom"
        iconName: "zoom_in_map"
        title: "Launcher zoom"
        subtitle: "Zoom the wallpaper further in when the app launcher opens"
        active: MatusConfig.wallpaper.launcherZoom
        checked: MatusConfig.wallpaper.launcherZoom
    }

    // Launcher Zoom Amount Slider
    MatusSliderRow {
        visible: MatusConfig.wallpaper.parallaxEnabled && MatusConfig.wallpaper.launcherZoom
        enabled: MatusConfig.wallpaper.enabled
        connected: true
        Layout.fillWidth: true
        iconName: "zoom_in_map"
        title: "Launcher zoom amount"
        subtitle: "How far the wallpaper zooms in for the launcher"
        value: Math.round((MatusConfig.wallpaper.launcherZoomAmount - 1.0) * 100)
        minValue: 1
        maxValue: 10
        unit: "%"
        defaultValue: 5

        onSliderValueChanged: newValue => {
            let calculatedZoom = 1.0 + (newValue / 100.0)
            if (Math.abs(MatusConfig.wallpaper.launcherZoomAmount - calculatedZoom) > 0.001) {
                MatusConfig.wallpaper.launcherZoomAmount = calculatedZoom
                MatusLogger.log("Set", "Wallpaper launcher zoom amount: " + newValue + "%")
            }
        }

        onResetClicked: () => {
            MatusConfig.wallpaper.launcherZoomAmount = 1.05
            MatusLogger.log("Set", "Wallpaper launcher zoom amount reset to 5%")
        }
    }

    // Parallax Zoom Depth Slider
    MatusSliderRow {
        visible: MatusConfig.wallpaper.parallaxEnabled
        enabled: MatusConfig.wallpaper.enabled
        connected: true
        Layout.fillWidth: true
        iconName: "zoom_in"
        title: "Parallax zoom depth"
        subtitle: "Overall wallpaper overscan and 3D depth margin"
        value: Math.round((MatusConfig.wallpaper.parallaxZoom - 1.0) * 100)
        minValue: 0
        maxValue: 10
        unit: "%"
        defaultValue: 7

        onSliderValueChanged: newValue => {
            let calculatedZoom = 1.0 + (newValue / 100.0)
            if (Math.abs(MatusConfig.wallpaper.parallaxZoom - calculatedZoom) > 0.001) {
                MatusConfig.wallpaper.parallaxZoom = calculatedZoom
                MatusLogger.log("Set", "Wallpaper parallax zoom: " + newValue + "%")
            }
        }

        onResetClicked: () => {
            MatusConfig.wallpaper.parallaxZoom = 1.07
            MatusLogger.log("Set", "Wallpaper parallax zoom reset to 7%")
        }
    }

    // Section 2: Transitions
    HubSectionHeader {
        text: "Wallpaper Transitions"
    }

    // Transitions Mode Selector GridTiles (Quickshell QML when Parallax is active; skwd GPU when off)
    HubTransitionIllustrator {
        tone: root.tone
        enabled: MatusConfig.wallpaper.enabled
        opacity: enabled ? 1.0 : Theming.opacityDisabled
        Layout.fillWidth: true

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }
    }

    // Contextual Transition Colour Controls (shown when a colourable skwd transition is selected)
    MatusConnectedRow {
        visible: MatusConfig.wallpaper.enabled && !MatusConfig.wallpaper.parallaxEnabled && root._colourSpec !== null
        interactive: false
        iconName: "palette"
        title: "Transition colours"
        subtitle: {
            if (root._colourSource === "palette")
                return "Matches your active Material 3 theme palette"
            if (root._colourSource === "custom")
                return "Using custom hex colours for each transition slot"
            return "Using built-in colours for this transition"
        }

        rightChildren: [
            MatusResetButton {
                isModified: root._colourModified
                onClicked: MatusWallpaperService.resetSkwdTransitionColors(root._activeSkwdShader)
            },
            Row {
                spacing: Math.round(4 * Theming.spacingMultiplier)

                MatusButton {
                    text: "Original"
                    size: MatusButton.Size.XS
                    tone: root.tone
                    active: root._colourSource === "original"
                    onClicked: MatusWallpaperService.setSkwdTransitionColorSource(root._activeSkwdShader, "original")
                }

                MatusButton {
                    text: "Theme"
                    size: MatusButton.Size.XS
                    tone: root.tone
                    active: root._colourSource === "palette"
                    onClicked: MatusWallpaperService.setSkwdTransitionColorSource(root._activeSkwdShader, "palette")
                }

                MatusButton {
                    text: "Custom"
                    size: MatusButton.Size.XS
                    tone: root.tone
                    active: root._colourSource === "custom"
                    onClicked: MatusWallpaperService.setSkwdTransitionColorSource(root._activeSkwdShader, "custom")
                }
            }
        ]
    }

    // Theme palette preview row when "Theme" mode is active
    MatusConnectedRow {
        visible: MatusConfig.wallpaper.enabled && !MatusConfig.wallpaper.parallaxEnabled && root._colourSpec !== null && root._colourSource === "palette"
        interactive: false
        iconName: "auto_awesome"
        title: "Active theme swatches"
        subtitle: "Synced automatically with Matugen"

        rightChildren: [
            Row {
                spacing: Math.round(10 * Theming.spacingMultiplier)

                Repeater {
                    model: root._colourSpec ? root._colourSpec.slots : []

                    Row {
                        required property var modelData

                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        Rectangle {
                            width: Math.round(18 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: MatusWallpaperService.skwdTransitionSlotPaletteColor(modelData.role)
                        }

                        MatusText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: root.tone ? root.tone.on : Theming.surfaceOn
                        }
                    }
                }
            }
        ]
    }

    // Custom hex slot rows when "Custom" mode is active
    Repeater {
        model: (MatusConfig.wallpaper.enabled && !MatusConfig.wallpaper.parallaxEnabled && root._colourSpec !== null && root._colourSource === "custom") ? root._colourSpec.slots : []

        MatusConnectedRow {
            id: slotRow

            required property var modelData

            readonly property string currentHex: MatusWallpaperService.skwdTransitionSlotHex(root._activeSkwdShader, slotRow.modelData.key)

            interactive: false
            iconName: "colorize"
            title: slotRow.modelData.label
            subtitle: "Default " + slotRow.modelData.defaultHex.toUpperCase()

            rightChildren: [
                // Quick M3 theme colour picks
                Row {
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    Repeater {
                        model: [Theming.primary, Theming.secondary, Theming.tertiary, Theming.surface]

                        Rectangle {
                            id: presetDot

                            required property color modelData

                            width: Math.round(20 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            color: presetDot.modelData
                            anchors.verticalCenter: parent.verticalCenter

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var hex = MatusWallpaperService._colorToHex(presetDot.modelData)
                                    MatusWallpaperService.setSkwdTransitionSlotColor(root._activeSkwdShader, slotRow.modelData.key, hex)
                                }
                            }
                        }
                    }
                },
                // Active swatch preview
                Rectangle {
                    width: Math.round(24 * Theming.paddingMultiplier)
                    height: width
                    radius: width / 2
                    color: slotRow.currentHex
                },
                // Hex input
                StyledTextInput {
                    width: Math.round(110 * Theming.paddingMultiplier)
                    text: slotRow.currentHex.toUpperCase()
                    placeholderText: "#RRGGBB"
                    tone: root.tone
                    onTextEdited: edited => {
                        if (/^#?[0-9a-fA-F]{6}$/.test(edited.trim()))
                            MatusWallpaperService.setSkwdTransitionSlotColor(root._activeSkwdShader, slotRow.modelData.key, edited)
                    }
                    onAccepted: {
                        if (/^#?[0-9a-fA-F]{6}$/.test(text.trim()))
                            MatusWallpaperService.setSkwdTransitionSlotColor(root._activeSkwdShader, slotRow.modelData.key, text)
                    }
                }
            ]
        }
    }

    // Section 3: Live Desktop Preview
    HubSectionHeader {
        text: "Desktop Live Preview"
    }

    // Live Preview Master Toggle
    MatusToggleRow {
        configKey: "wallpaper.livePreview"
        iconName: "visibility"
        title: "Live desktop preview"
        subtitle: "Preview wallpapers directly on the desktop canvas while browsing in launcher"
        enabled: MatusConfig.wallpaper.enabled
        active: MatusConfig.wallpaper.livePreview
        checked: MatusConfig.wallpaper.livePreview
    }

    // Live Preview Illustrator (Mini render of WallpaperView.qml with auto-playing wallpaper cycle & live background update)
    HubLivePreviewIllustrator {
        tone: root.tone
        enabled: MatusConfig.wallpaper.enabled
        pageShown: root.revealActive
        opacity: enabled ? 1.0 : Theming.opacityDisabled

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }
    }

    // Section 4: Window Blur
    HubSectionHeader {
        text: "Window Blur"
    }

    // Blur When Windows Open
    MatusToggleRow {
        configKey: "wallpaper.windowBlur.enabled"
        iconName: "blur_on"
        title: "Blur background when windows open"
        subtitle: "May significantly impact performance on lower-end hardware"
        enabled: MatusConfig.wallpaper.enabled
        active: MatusConfig.wallpaper.windowBlur.enabled
        checked: MatusConfig.wallpaper.windowBlur.enabled
    }

    // Frost Dim Strength Slider
    MatusSliderRow {
        enabled: MatusConfig.wallpaper.enabled && MatusConfig.wallpaper.windowBlur.enabled
        connected: true
        Layout.fillWidth: true
        configKey: "wallpaper.windowBlur.dimStrength"
        iconName: "opacity"
        title: "Dim strength"
        subtitle: "Tint the frost toward the theme surface color"
        value: MatusConfig.wallpaper.windowBlur.dimStrength
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 60
    }

    // Blur Strength Slider — compositor-managed wallpapers use Hyprland's own blur config instead
    MatusSliderRow {
        visible: !MatusWallpaperService.walldRendering
        enabled: MatusConfig.wallpaper.windowBlur.enabled
        connected: true
        Layout.fillWidth: true
        configKey: "wallpaper.windowBlur.radius"
        iconName: "blur_linear"
        title: "Blur strength"
        subtitle: "Frost intensity applied over the blurred desktop"
        value: MatusConfig.wallpaper.windowBlur.radius
        minValue: 0
        maxValue: 100
        unit: "%"
        defaultValue: 100
    }

    // Frost Fade Duration Slider — compositor-managed wallpapers fade via Hyprland instead
    MatusSliderRow {
        visible: !MatusWallpaperService.walldRendering
        enabled: MatusConfig.wallpaper.windowBlur.enabled
        connected: true
        Layout.fillWidth: true
        configKey: "wallpaper.windowBlur.fadeMs"
        iconName: "transition_fade"
        title: "Fade duration"
        subtitle: "Frost fade on the shell-managed wallpaper · 0 snaps in instantly"
        value: MatusConfig.wallpaper.windowBlur.fadeMs
        minValue: 0
        maxValue: 500
        unit: "ms"
        stepSize: 10
        defaultValue: 300
    }

    // Section 5: Live & Video Wallpapers
    HubSectionHeader {
        text: "Live & Video Wallpapers"
    }

    // Pause on Window Appear
    MatusToggleRow {
        configKey: "wallpaper.pauseOnWindow"
        iconName: "desktop_windows"
        title: "Pause on window appear"
        subtitle: "Pause playback when windows are visible on the workspace to conserve GPU resources"
        enabled: MatusConfig.wallpaper.enabled && !MatusGamemodeService.isLocked("wallpaper")
        active: MatusConfig.wallpaper.pauseOnWindow
        checked: MatusConfig.wallpaper.pauseOnWindow
    }

    // Pause on Battery
    MatusToggleRow {
        configKey: "wallpaper.pauseOnBattery"
        iconName: "battery_saver"
        title: "Pause on battery power"
        subtitle: {
            if (!MatusBatteryService.isPresent)
                return "No battery detected"
            if (MatusWallpaperService.ecoPauseActive)
                return "Eco pause active · Playback paused to conserve battery"
            return "Pause playback while running on battery power"
        }
        enabled: MatusConfig.wallpaper.enabled && MatusBatteryService.isPresent && !MatusGamemodeService.isLocked("wallpaper")
        active: MatusConfig.wallpaper.pauseOnBattery
        checked: MatusConfig.wallpaper.pauseOnBattery
    }

    // Battery Scene Optimization
    MatusToggleRow {
        configKey: "wallpaper.optimizeScenesOnBattery"
        iconName: "animation"
        title: "Optimize scenes on battery"
        subtitle: {
            if (!MatusBatteryService.isPresent)
                return "No battery detected"
            return "Clamp Wallpaper Engine scenes on battery (1280p cap, fewer effects, no particles)"
        }
        enabled: MatusConfig.wallpaper.enabled && MatusBatteryService.isPresent && !MatusGamemodeService.isLocked("wallpaper")
        active: MatusConfig.wallpaper.optimizeScenesOnBattery
        checked: MatusConfig.wallpaper.optimizeScenesOnBattery
        onToggled: {
            MatusWallpaperService.syncWalldBatteryAfterConfigWrite()
        }
    }

    // Section 6: Wallpaper Engine
    HubSectionHeader {
        text: "Wallpaper Engine"
    }

    // Workshop Directory Card
    MatusConnectedRow {
        interactive: false
        enabled: MatusConfig.wallpaper.enabled
        active: true
        iconName: "sports_esports"
        title: "Steam Workshop path"
        subtitle: {
            if (root.validationError.length > 0)
                return root.validationError
            if (MatusWallpaperService.weError && MatusWallpaperService.weError.length > 0)
                return MatusWallpaperService.weError
            if (MatusConfig.wallpaper.weWorkshopDir && MatusConfig.wallpaper.weWorkshopDir.length > 0)
                return MatusConfig.wallpaper.weWorkshopDir
            if (MatusWallpaperService.weWorkshopDir && MatusWallpaperService.weWorkshopDir.length > 0)
                return MatusWallpaperService.weWorkshopDir + " (Auto-detected)"
            return "No workshop directory detected (requires steamapps/workshop/content/431960)"
        }

        rightChildren: [
            MatusResetButton {
                isModified: MatusConfig.wallpaper.weWorkshopDir !== ""
                onClicked: root.resetWorkshopDir()
            },
            MatusButton {
                iconName: "folder_open"
                text: "Browse"
                size: MatusButton.Size.S
                customColor: root.tone ? root.tone.acc : Theming.primary
                customTextColor: root.tone ? root.tone.accOn : Theming.primaryOn
                onClicked: root.pickWorkshopDir()
            }
        ]
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Style.Components

// Hub Hyprland Appearance subpage configuring animations, layouts, gaps, rounding, blur, shadows, and effects.
HubPageBase {
    id: root

    property bool _advancedBlurOpen: false
    property bool _effectsOpen: false

    readonly property bool _overrideActive: MatusWindowsService.overrideActive
    readonly property var _s: MatusWindowsService.state ?? ({})
    readonly property var _dwindle: root._s.dwindle ?? ({})
    readonly property var _master: root._s.master ?? ({})
    readonly property var _scrolling: root._s.scrolling ?? ({})
    readonly property var _blur: root._s.blur ?? ({})
    readonly property var _shadow: root._s.shadow ?? ({})
    readonly property var _motionBlur: root._s.motionBlur ?? ({})
    readonly property var _wobble: root._s.wobble ?? ({})
    readonly property string _tilingLayout: String(root._s.tilingLayout ?? "dwindle")
    readonly property string _animProfile: String(root._s.animationProfile ?? "m3-expressive")
    readonly property string _wsStyle: String(root._s.workspaceStyle ?? "slide")
    readonly property bool _opacitySingle: root._s.opacitySingleMode ?? false

    readonly property var _wsStyles: [
        {
            id: "slide",
            label: "Slide"
        },
        {
            id: "slidevert",
            label: "Slide Vertical"
        },
        {
            id: "slidefade",
            label: "Slide Fade"
        },
        {
            id: "slidefadevert",
            label: "Slide Fade Vertical"
        }
    ]

    readonly property var _layoutOptions: [
        {
            id: "dwindle",
            label: "Dwindle"
        },
        {
            id: "master",
            label: "Master"
        },
        {
            id: "scrolling",
            label: "Scrolling"
        }
    ]

    readonly property var _masterOrientations: ["left", "right", "top", "bottom", "center"]
    readonly property var _masterNewStatuses: ["master", "slave", "inherit"]
    readonly property var _scrollDirections: ["right", "left", "down", "up"]
    readonly property var _shadowOffsets: ["0 2", "0 4", "0 0", "2 4"]

    function _indexById(arr: var, id: string): int {
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id)
                return i
        }
        return 0
    }

    function _labelsOf(arr: var): var {
        const out = []
        for (let i = 0; i < arr.length; i++)
            out.push(arr[i].label)
        return out
    }

    title: "Hyprland"
    isSubPage: true
    floatingAction: actionsFab

    Component.onCompleted: MatusWindowsService.refresh()

    // Floating action menu for Reset all to defaults when overrides exist
    Item {
        visible: false

        MatusFabMenu {
            id: actionsFab

            visible: MatusWindowsService.hasOverrides
            tone: root.tone
            iconName: "restart_alt"
            model: [
                {
                    label: "Reset all to defaults",
                    icon: "restart_alt"
                }
            ]
            onSelected: index => {
                actionsFab.expanded = false
                if (index === 0)
                    MatusWindowsService.resetAll()
            }
        }
    }

    // Override inactive warning banner
    MatusConnectedRect {
        visible: !root._overrideActive
        Layout.fillWidth: true
        Layout.bottomMargin: Math.round(10 * Theming.spacingMultiplier)
        first: true
        last: true
        tone: root.tone
        color: root.tone.row
        implicitHeight: warnRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)

        RowLayout {
            id: warnRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignVCenter
                restShape: MaterialShape.Shape.Cookie6Sided
                iconName: "lock"
                iconSize: Theming.iconSizeSm
                padding: Math.round(11 * Theming.paddingMultiplier)
                containerColor: root.tone.acc
                iconColor: root.tone.accOn
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "Window overrides require Matushell's Hyprland Lua config"
                    color: root.tone.on
                    size: Math.round(14 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                }

                MatusText {
                    Layout.fillWidth: true
                    text: "Changes are disabled until shell-override.lua is loaded."
                    color: root.tone.onVariant
                    size: Math.round(12 * Theming.fontMultiplier)
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                radius: height / 2
                color: root.tone.well
                implicitWidth: setupRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
                implicitHeight: Math.round(28 * Theming.paddingMultiplier)

                RowLayout {
                    id: setupRow

                    anchors.centerIn: parent
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: "terminal"
                        color: root.tone.on
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                    }

                    MatusText {
                        text: "matus setup"
                        color: root.tone.on
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        font.family: Theming.fontFamilyMono
                    }
                }
            }
        }
    }

    // Daemon error banner
    MatusConnectedRect {
        visible: MatusWindowsService.error !== ""
        Layout.fillWidth: true
        Layout.bottomMargin: Math.round(10 * Theming.spacingMultiplier)
        first: true
        last: true
        tone: root.tone
        color: Theming.errorContainer
        implicitHeight: errRow.implicitHeight + Math.round(24 * Theming.paddingMultiplier)

        RowLayout {
            id: errRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(12 * Theming.spacingMultiplier)

            MatusIcon {
                text: "error"
                color: Theming.errorContainerOn
                font.pixelSize: Theming.iconSize
            }

            MatusText {
                Layout.fillWidth: true
                text: MatusWindowsService.error
                color: Theming.errorContainerOn
                size: Math.round(13 * Theming.fontMultiplier)
                wrapMode: Text.WordWrap
            }

            MatusButton {
                text: "Retry"
                size: MatusButton.Size.XS
                tone: root.tone
                onClicked: MatusWindowsService.refresh()
            }
        }
    }

    // Section 1: Live Preview
    HyprlandPreviewCard {
        id: previewCard

        Layout.fillWidth: true
        first: true
        last: true
        tone: root.tone
        windowState: root._s
    }

    // Animations
    HubSectionHeader {
        text: "Animations"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            iconName: "motion_photos_on"
            title: "Animations"
            subtitle: "Enable Hyprland window and workspace animations"
            checked: root._s.animationsEnabled ?? true
            isOverridden: MatusWindowsService.isOverridden("animationsEnabled")
            onToggled: MatusWindowsService.patch({
                animationsEnabled: !(root._s.animationsEnabled ?? true)
            }, true)
            onResetClicked: MatusWindowsService.resetField("animationsEnabled")
        }

        HyprlandAnimationPicker {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            currentProfile: root._animProfile
            isOverridden: MatusWindowsService.isOverridden("animationProfile")
            onProfileSelected: profileId => {
                MatusWindowsService.patch({
                    animationProfile: profileId
                }, true)
                previewCard.play(profileId, "")
            }
            onProfileHovered: profileId => previewCard.play(profileId, "")
            onResetClicked: MatusWindowsService.resetField("animationProfile")
        }

        HyprlandDecimalSliderRow {
            visible: root._animProfile === "simple"
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "speed"
            title: "Animation speed"
            subtitle: "Speed multiplier for simple animations"
            minValue: 20
            maxValue: 200
            stepSize: 5
            decimals: 0
            unit: "%"
            value: Number(root._s.animationSpeed ?? 100)
            isOverridden: MatusWindowsService.isOverridden("animationSpeed")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    animationSpeed: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("animationSpeed")
        }

        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            implicitHeight: wsCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: wsCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        Layout.fillWidth: true
                        icon: "transition_slide"
                        shape: MaterialShape.Shape.Cookie6Sided
                        title: "Workspace transition"
                        subtitle: "Style used when switching workspaces"
                        tone: root.tone
                    }

                    MatusResetButton {
                        Layout.alignment: Qt.AlignVCenter
                        tone: root.tone
                        isModified: MatusWindowsService.isOverridden("workspaceStyle")
                        onClicked: MatusWindowsService.resetField("workspaceStyle")
                    }
                }

                MatusConnectedButton {
                    Layout.fillWidth: true
                    fillWidth: true
                    tone: root.tone
                    mode: MatusConnectedButton.Mode.TextOnly
                    model: root._labelsOf(root._wsStyles)
                    currentIndex: root._indexById(root._wsStyles, root._wsStyle)
                    onSelected: index => {
                        const styleId = root._wsStyles[index].id
                        MatusWindowsService.patch({
                            workspaceStyle: styleId
                        }, true)
                        previewCard.play("", styleId)
                    }
                }
            }
        }
    }

    // Tiling
    HubSectionHeader {
        text: "Tiling"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // Layout mode segmented control
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            implicitHeight: layoutSegCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: layoutSegCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        Layout.fillWidth: true
                        icon: "grid_view"
                        shape: MaterialShape.Shape.Clover4Leaf
                        title: "Tiling layout"
                        subtitle: "Window placement strategy for new tiled windows"
                        tone: root.tone
                    }

                    MatusResetButton {
                        Layout.alignment: Qt.AlignVCenter
                        tone: root.tone
                        isModified: MatusWindowsService.isOverridden("tilingLayout")
                        onClicked: MatusWindowsService.resetField("tilingLayout")
                    }
                }

                MatusConnectedButton {
                    Layout.fillWidth: true
                    fillWidth: true
                    tone: root.tone
                    mode: MatusConnectedButton.Mode.TextOnly
                    model: root._labelsOf(root._layoutOptions)
                    currentIndex: root._indexById(root._layoutOptions, root._tilingLayout)
                    onSelected: index => MatusWindowsService.patch({
                            tilingLayout: root._layoutOptions[index].id
                        }, true)
                }
            }
        }

        // Dynamic next-window placement diagram
        HyprlandLayoutDiagram {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            tilingLayout: root._tilingLayout
            dwindle: root._dwindle
            master: root._master
            scrolling: root._scrolling
        }

        // Active layout settings: Dwindle
        ColumnLayout {
            visible: root._tilingLayout === "dwindle"
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "splitscreen"
                title: "Preserve split"
                subtitle: "Keep split direction when rearranging windows"
                checked: root._dwindle.preserveSplit ?? true
                isOverridden: MatusWindowsService.isOverridden("dwindle.preserveSplit")
                onToggled: MatusWindowsService.patch({
                    dwindle: {
                        preserveSplit: !(root._dwindle.preserveSplit ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("dwindle.preserveSplit")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "auto_awesome_mosaic"
                title: "Smart split"
                subtitle: "Split based on pointer position inside the window"
                checked: root._dwindle.smartSplit ?? false
                isOverridden: MatusWindowsService.isOverridden("dwindle.smartSplit")
                onToggled: MatusWindowsService.patch({
                    dwindle: {
                        smartSplit: !(root._dwindle.smartSplit ?? false)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("dwindle.smartSplit")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                iconName: "aspect_ratio"
                title: "Smart resizing"
                subtitle: "Resize the nearest split edge when dragging borders"
                checked: root._dwindle.smartResizing ?? true
                isOverridden: MatusWindowsService.isOverridden("dwindle.smartResizing")
                onToggled: MatusWindowsService.patch({
                    dwindle: {
                        smartResizing: !(root._dwindle.smartResizing ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("dwindle.smartResizing")
            }
        }

        // Active layout settings: Master
        ColumnLayout {
            visible: root._tilingLayout === "master"
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "view_sidebar"
                title: "Master factor"
                subtitle: "Proportion of screen width given to the master pane"
                minValue: 0.25
                maxValue: 0.85
                stepSize: 0.05
                decimals: 2
                value: Number(root._master.mfact ?? 0.55)
                isOverridden: MatusWindowsService.isOverridden("master.mfact")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        master: {
                            mfact: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("master.mfact")
            }

            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                implicitHeight: orientCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: orientCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubOptionGrid {
                        Layout.fillWidth: true
                        tone: root.tone
                        iconName: "pivot_table_chart"
                        title: "Orientation"
                        subtitle: "Where the master pane sits"
                        columns: 5
                        tileHeight: Math.round(78 * Theming.paddingMultiplier)
                        currentValue: String(root._master.orientation ?? "left")
                        model: [
                            {
                                value: "left",
                                label: "Left",
                                icon: "align_horizontal_left"
                            },
                            {
                                value: "right",
                                label: "Right",
                                icon: "align_horizontal_right"
                            },
                            {
                                value: "top",
                                label: "Top",
                                icon: "align_vertical_top"
                            },
                            {
                                value: "bottom",
                                label: "Bottom",
                                icon: "align_vertical_bottom"
                            },
                            {
                                value: "center",
                                label: "Center",
                                icon: "align_horizontal_center"
                            }
                        ]
                        onSelected: value => MatusWindowsService.patch({
                                master: {
                                    orientation: value
                                }
                            }, true)
                    }
                }
            }

            MatusConnectedRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                interactive: false
                iconName: "add_box"
                title: "New window status"
                subtitle: "Whether newly opened windows become master or join the stack"

                rightChildren: [
                    MatusResetButton {
                        tone: root.tone
                        isModified: MatusWindowsService.isOverridden("master.newStatus")
                        onClicked: MatusWindowsService.resetField("master.newStatus")
                    },
                    MatusConnectedButton {
                        tone: root.tone
                        mode: MatusConnectedButton.Mode.TextOnly
                        model: ["Master", "Slave", "Inherit"]
                        currentIndex: Math.max(0, root._masterNewStatuses.indexOf(String(root._master.newStatus ?? "slave")))
                        onSelected: index => MatusWindowsService.patch({
                                master: {
                                    newStatus: root._masterNewStatuses[index]
                                }
                            }, true)
                    }
                ]
            }
        }

        // Active layout settings: Scrolling
        ColumnLayout {
            visible: root._tilingLayout === "scrolling"
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "view_column"
                title: "Column width"
                subtitle: "Default fraction of monitor width per column"
                minValue: 0.2
                maxValue: 1.0
                stepSize: 0.05
                decimals: 2
                value: Number(root._scrolling.columnWidth ?? 0.5)
                isOverridden: MatusWindowsService.isOverridden("scrolling.columnWidth")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        scrolling: {
                            columnWidth: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("scrolling.columnWidth")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "fullscreen"
                title: "Fullscreen on single column"
                subtitle: "Expand a lone column to fill the monitor"
                checked: root._scrolling.fullscreenOnOneColumn ?? true
                isOverridden: MatusWindowsService.isOverridden("scrolling.fullscreenOnOneColumn")
                onToggled: MatusWindowsService.patch({
                    scrolling: {
                        fullscreenOnOneColumn: !(root._scrolling.fullscreenOnOneColumn ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("scrolling.fullscreenOnOneColumn")
            }

            MatusConnectedRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                interactive: false
                active: true
                iconName: "center_focus_strong"
                title: "Focus fit method"
                subtitle: "How focused columns align inside the viewport"

                rightChildren: [
                    MatusResetButton {
                        tone: root.tone
                        isModified: MatusWindowsService.isOverridden("scrolling.focusFitMethod")
                        onClicked: MatusWindowsService.resetField("scrolling.focusFitMethod")
                    },
                    MatusConnectedButton {
                        tone: root.tone
                        mode: MatusConnectedButton.Mode.TextOnly
                        model: ["Center", "Fit"]
                        currentIndex: Math.max(0, Math.min(1, Math.round(root._scrolling.focusFitMethod ?? 1)))
                        onSelected: index => MatusWindowsService.patch({
                                scrolling: {
                                    focusFitMethod: index
                                }
                            }, true)
                    }
                ]
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "my_location"
                title: "Follow focus"
                subtitle: "Automatically scroll to keep the focused column visible"
                checked: root._scrolling.followFocus ?? true
                isOverridden: MatusWindowsService.isOverridden("scrolling.followFocus")
                onToggled: MatusWindowsService.patch({
                    scrolling: {
                        followFocus: !(root._scrolling.followFocus ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("scrolling.followFocus")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "straighten"
                title: "Follow minimum visible"
                subtitle: "Minimum visible ratio before the strip scrolls"
                minValue: 0.0
                maxValue: 1.0
                stepSize: 0.05
                decimals: 2
                value: Number(root._scrolling.followMinVisible ?? 0.4)
                isOverridden: MatusWindowsService.isOverridden("scrolling.followMinVisible")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        scrolling: {
                            followMinVisible: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("scrolling.followMinVisible")
            }

            MatusTextInputRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "width"
                title: "Explicit column widths"
                subtitle: "Comma-separated preset widths cycled by resize actions"
                placeholderText: "0.333, 0.5, 0.667, 1.0"
                inputText: String(root._scrolling.explicitColumnWidths ?? "")
                isModified: MatusWindowsService.isOverridden("scrolling.explicitColumnWidths")
                commitOnFocusLoss: true
                onTextSubmitted: txt => MatusWindowsService.patch({
                        scrolling: {
                            explicitColumnWidths: txt
                        }
                    }, true)
                onResetClicked: MatusWindowsService.resetField("scrolling.explicitColumnWidths")
            }

            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                implicitHeight: dirCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: dirCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubOptionGrid {
                        Layout.fillWidth: true
                        tone: root.tone
                        iconName: "swap_horiz"
                        title: "Scroll direction"
                        subtitle: "Direction new columns append along the strip"
                        columns: 4
                        tileHeight: Math.round(78 * Theming.paddingMultiplier)
                        currentValue: String(root._scrolling.direction ?? "right")
                        model: [
                            {
                                value: "right",
                                label: "Right",
                                icon: "arrow_forward"
                            },
                            {
                                value: "left",
                                label: "Left",
                                icon: "arrow_back"
                            },
                            {
                                value: "down",
                                label: "Down",
                                icon: "arrow_downward"
                            },
                            {
                                value: "up",
                                label: "Up",
                                icon: "arrow_upward"
                            }
                        ]
                        onSelected: value => MatusWindowsService.patch({
                                scrolling: {
                                    direction: value
                                }
                            }, true)
                    }
                }
            }
        }
    }

    // Gaps
    HubSectionHeader {
        text: "Gaps"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandGapsIllustrator {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            gapsIn: Number(root._s.gapsIn ?? 5)
            gapsOut: Number(root._s.gapsOut ?? 10)
            workspaceGaps: Number(root._s.gapsWorkspaces ?? 0)
            singleWindowGapsOut: Number(root._s.singleWindowGapsOut ?? 30)
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "space_bar"
            title: "Inner gaps"
            subtitle: "Space between adjacent tiled windows"
            minValue: 0
            maxValue: 32
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._s.gapsIn ?? 5)
            isOverridden: MatusWindowsService.isOverridden("gapsIn")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    gapsIn: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("gapsIn")
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "border_outer"
            title: "Outer gaps"
            subtitle: "Space between windows and screen edges"
            minValue: 0
            maxValue: 48
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._s.gapsOut ?? 10)
            isOverridden: MatusWindowsService.isOverridden("gapsOut")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    gapsOut: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("gapsOut")
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "crop_free"
            title: "Single window outer gaps"
            subtitle: "Outer gap used when only one window is open"
            minValue: 0
            maxValue: 48
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._s.singleWindowGapsOut ?? 30)
            isOverridden: MatusWindowsService.isOverridden("singleWindowGapsOut")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    singleWindowGapsOut: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("singleWindowGapsOut")
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "view_carousel"
            title: "Workspace gaps"
            subtitle: "Extra space between sliding workspaces"
            minValue: 0
            maxValue: 100
            stepSize: 5
            decimals: 0
            unit: " px"
            value: Number(root._s.gapsWorkspaces ?? 0)
            isOverridden: MatusWindowsService.isOverridden("gapsWorkspaces")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    gapsWorkspaces: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("gapsWorkspaces")
        }
    }

    // Corners & Borders
    HubSectionHeader {
        text: "Corners & Borders"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            iconName: "rounded_corner"
            title: "Rounding"
            subtitle: "Corner radius of windows in pixels"
            minValue: 0
            maxValue: 32
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._s.rounding ?? 14)
            isOverridden: MatusWindowsService.isOverridden("rounding")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    rounding: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("rounding")
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "line_curve"
            title: "Rounding power"
            subtitle: "Curve smoothness (2.0 is circular, higher is squircle)"
            minValue: 1.0
            maxValue: 10.0
            stepSize: 0.25
            decimals: 2
            value: Number(root._s.roundingPower ?? 2.0)
            isOverridden: MatusWindowsService.isOverridden("roundingPower")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    roundingPower: v
                }, false)
            onResetClicked: MatusWindowsService.resetField("roundingPower")
        }

        HyprlandDecimalSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "border_style"
            title: "Border size"
            subtitle: "Window frame thickness in pixels"
            minValue: 0
            maxValue: 10
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._s.borderSize ?? 2)
            isOverridden: MatusWindowsService.isOverridden("borderSize")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    borderSize: Math.round(v)
                }, false)
            onResetClicked: MatusWindowsService.resetField("borderSize")
        }
    }

    // Opacity
    HubSectionHeader {
        text: "Opacity"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            iconName: "opacity"
            title: "Single opacity mode"
            subtitle: "Use one opacity value for both active and inactive windows"
            checked: root._opacitySingle
            isOverridden: MatusWindowsService.isOverridden("opacitySingleMode")
            onToggled: MatusWindowsService.patch({
                opacitySingleMode: !root._opacitySingle
            }, true)
            onResetClicked: MatusWindowsService.resetField("opacitySingleMode")
        }

        HyprlandDecimalSliderRow {
            visible: root._opacitySingle
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "contrast"
            title: "Window opacity"
            subtitle: "Global opacity for all windows"
            minValue: 0.2
            maxValue: 1.0
            stepSize: 0.02
            decimals: 2
            value: Number(root._s.singleWindowOpacity ?? 1.0)
            isOverridden: MatusWindowsService.isOverridden("singleWindowOpacity")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    singleWindowOpacity: v
                }, false)
            onResetClicked: MatusWindowsService.resetField("singleWindowOpacity")
        }

        HyprlandDecimalSliderRow {
            visible: !root._opacitySingle
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "brightness_high"
            title: "Active opacity"
            subtitle: "Opacity of the focused window"
            minValue: 0.2
            maxValue: 1.0
            stepSize: 0.02
            decimals: 2
            value: Number(root._s.activeOpacity ?? 1.0)
            isOverridden: MatusWindowsService.isOverridden("activeOpacity")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    activeOpacity: v
                }, false)
            onResetClicked: MatusWindowsService.resetField("activeOpacity")
        }

        HyprlandDecimalSliderRow {
            visible: !root._opacitySingle
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "brightness_low"
            title: "Inactive opacity"
            subtitle: "Opacity of unfocused windows"
            minValue: 0.2
            maxValue: 1.0
            stepSize: 0.02
            decimals: 2
            value: Number(root._s.inactiveOpacity ?? 0.92)
            isOverridden: MatusWindowsService.isOverridden("inactiveOpacity")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    inactiveOpacity: v
                }, false)
            onResetClicked: MatusWindowsService.resetField("inactiveOpacity")
        }
    }

    // Blur
    HubSectionHeader {
        text: "Blur"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: !(root._blur.enabled ?? true)
            iconName: "blur_on"
            title: "Window blur"
            subtitle: "Apply frosted background blur behind translucent windows"
            checked: root._blur.enabled ?? true
            isOverridden: MatusWindowsService.isOverridden("blur.enabled")
            onToggled: MatusWindowsService.patch({
                blur: {
                    enabled: !(root._blur.enabled ?? true)
                }
            }, true)
            onResetClicked: MatusWindowsService.resetField("blur.enabled")
        }

        HyprlandDecimalSliderRow {
            visible: root._blur.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "blur_circular"
            title: "Blur size"
            subtitle: "Radius of the blur kernel"
            minValue: 1
            maxValue: 20
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._blur.size ?? 8)
            isOverridden: MatusWindowsService.isOverridden("blur.size")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    blur: {
                        size: Math.round(v)
                    }
                }, false)
            onResetClicked: MatusWindowsService.resetField("blur.size")
        }

        HyprlandDecimalSliderRow {
            visible: root._blur.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "layers"
            title: "Blur passes"
            subtitle: "Number of blur iterations (higher is smoother)"
            minValue: 1
            maxValue: 4
            stepSize: 1
            decimals: 0
            value: Number(root._blur.passes ?? 2)
            isOverridden: MatusWindowsService.isOverridden("blur.passes")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    blur: {
                        passes: Math.round(v)
                    }
                }, false)
            onResetClicked: MatusWindowsService.resetField("blur.passes")
        }

        // Collapsible Advanced Blur header
        MatusConnectedRow {
            visible: root._blur.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: !root._advancedBlurOpen
            iconName: "tune"
            title: "Advanced blur"
            subtitle: "X-ray, popups, noise, brightness, contrast, and vibrancy"
            active: root._advancedBlurOpen
            onClicked: root._advancedBlurOpen = !root._advancedBlurOpen

            rightChildren: [
                MatusIcon {
                    text: root._advancedBlurOpen ? "expand_less" : "expand_more"
                    color: root.tone.on
                    font.pixelSize: Theming.iconSize
                }
            ]
        }

        ColumnLayout {
            visible: (root._blur.enabled ?? true) && root._advancedBlurOpen
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "filter_none"
                title: "X-ray blur"
                subtitle: "Ignore other floating windows behind blur"
                checked: root._blur.xray ?? false
                isOverridden: MatusWindowsService.isOverridden("blur.xray")
                onToggled: MatusWindowsService.patch({
                    blur: {
                        xray: !(root._blur.xray ?? false)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("blur.xray")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "workspaces"
                title: "Blur special workspaces"
                subtitle: "Blur the background behind special workspaces"
                checked: root._blur.special ?? true
                isOverridden: MatusWindowsService.isOverridden("blur.special")
                onToggled: MatusWindowsService.patch({
                    blur: {
                        special: !(root._blur.special ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("blur.special")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "menu_open"
                title: "Blur popups"
                subtitle: "Blur context menus and dropdown popups"
                checked: root._blur.popups ?? true
                isOverridden: MatusWindowsService.isOverridden("blur.popups")
                onToggled: MatusWindowsService.patch({
                    blur: {
                        popups: !(root._blur.popups ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("blur.popups")
            }

            HyprlandToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "keyboard"
                title: "Blur input methods"
                subtitle: "Blur candidate overlays from IMEs"
                checked: root._blur.inputMethods ?? true
                isOverridden: MatusWindowsService.isOverridden("blur.inputMethods")
                onToggled: MatusWindowsService.patch({
                    blur: {
                        inputMethods: !(root._blur.inputMethods ?? true)
                    }
                }, true)
                onResetClicked: MatusWindowsService.resetField("blur.inputMethods")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "grain"
                title: "Blur noise"
                subtitle: "Subtle film grain to prevent color banding"
                minValue: 0.0
                maxValue: 0.2
                stepSize: 0.005
                decimals: 4
                value: Number(root._blur.noise ?? 0.0117)
                isOverridden: MatusWindowsService.isOverridden("blur.noise")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        blur: {
                            noise: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("blur.noise")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "brightness_6"
                title: "Blur brightness"
                subtitle: "Luminance multiplier applied to blurred surfaces"
                minValue: 0.0
                maxValue: 2.0
                stepSize: 0.02
                decimals: 3
                value: Number(root._blur.brightness ?? 0.8172)
                isOverridden: MatusWindowsService.isOverridden("blur.brightness")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        blur: {
                            brightness: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("blur.brightness")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "contrast"
                title: "Blur contrast"
                subtitle: "Contrast modulation for blurred layers"
                minValue: 0.0
                maxValue: 2.0
                stepSize: 0.02
                decimals: 3
                value: Number(root._blur.contrast ?? 0.8916)
                isOverridden: MatusWindowsService.isOverridden("blur.contrast")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        blur: {
                            contrast: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("blur.contrast")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "palette"
                title: "Vibrancy"
                subtitle: "Color saturation boost inside blurred areas"
                minValue: 0.0
                maxValue: 1.0
                stepSize: 0.02
                decimals: 3
                value: Number(root._blur.vibrancy ?? 0.1696)
                isOverridden: MatusWindowsService.isOverridden("blur.vibrancy")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        blur: {
                            vibrancy: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("blur.vibrancy")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                iconName: "tonality"
                title: "Vibrancy darkness"
                subtitle: "How strongly vibrant tints affect dark colors"
                minValue: 0.0
                maxValue: 1.0
                stepSize: 0.02
                decimals: 3
                value: Number(root._blur.vibrancyDarkness ?? 0.0)
                isOverridden: MatusWindowsService.isOverridden("blur.vibrancyDarkness")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        blur: {
                            vibrancyDarkness: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("blur.vibrancyDarkness")
            }
        }
    }

    // Shadows
    HubSectionHeader {
        text: "Shadows"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: !(root._shadow.enabled ?? true)
            iconName: "shadow"
            title: "Drop shadows"
            subtitle: "Render soft shadows behind windows"
            checked: root._shadow.enabled ?? true
            isOverridden: MatusWindowsService.isOverridden("shadow.enabled")
            onToggled: MatusWindowsService.patch({
                shadow: {
                    enabled: !(root._shadow.enabled ?? true)
                }
            }, true)
            onResetClicked: MatusWindowsService.resetField("shadow.enabled")
        }

        HyprlandDecimalSliderRow {
            visible: root._shadow.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "blur_linear"
            title: "Shadow range"
            subtitle: "Spread distance of window drop shadows"
            minValue: 0
            maxValue: 48
            stepSize: 1
            decimals: 0
            unit: " px"
            value: Number(root._shadow.range ?? 16)
            isOverridden: MatusWindowsService.isOverridden("shadow.range")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    shadow: {
                        range: Math.round(v)
                    }
                }, false)
            onResetClicked: MatusWindowsService.resetField("shadow.range")
        }

        HyprlandDecimalSliderRow {
            visible: root._shadow.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "gradient"
            title: "Shadow falloff"
            subtitle: "Render power controlling shadow softness (1–4)"
            minValue: 1
            maxValue: 4
            stepSize: 1
            decimals: 0
            value: Number(root._shadow.renderPower ?? 3)
            isOverridden: MatusWindowsService.isOverridden("shadow.renderPower")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    shadow: {
                        renderPower: Math.round(v)
                    }
                }, false)
            onResetClicked: MatusWindowsService.resetField("shadow.renderPower")
        }

        MatusConnectedRect {
            visible: root._shadow.enabled ?? true
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            implicitHeight: offsetCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: offsetCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                HubOptionGrid {
                    Layout.fillWidth: true
                    tone: root.tone
                    iconName: "open_with"
                    title: "Shadow offset"
                    subtitle: "Horizontal and vertical shadow shift (px)"
                    columns: 5
                    tileHeight: Math.round(78 * Theming.paddingMultiplier)
                    currentValue: String(root._shadow.offset ?? "0 0")
                    model: [
                        {
                            value: "0 0",
                            label: "0 0",
                            icon: "filter_center_focus"
                        },
                        {
                            value: "0 2",
                            label: "0 2",
                            icon: "south"
                        },
                        {
                            value: "0 4",
                            label: "0 4",
                            icon: "arrow_downward"
                        },
                        {
                            value: "2 2",
                            label: "2 2",
                            icon: "south_east"
                        },
                        {
                            value: "4 4",
                            label: "4 4",
                            icon: "call_received"
                        }
                    ]
                    onSelected: value => MatusWindowsService.patch({
                            shadow: {
                                offset: value
                            }
                        }, true)
                }
            }
        }
    }

    // Motion Blur
    HubSectionHeader {
        text: "Motion Blur"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: !(root._motionBlur.enabled ?? false)
            iconName: "motion_blur"
            title: "Motion blur"
            subtitle: "Blur fast-moving windows during animations"
            checked: root._motionBlur.enabled ?? false
            isOverridden: MatusWindowsService.isOverridden("motionBlur.enabled")
            onToggled: MatusWindowsService.patch({
                motionBlur: {
                    enabled: !(root._motionBlur.enabled ?? false)
                }
            }, true)
            onResetClicked: MatusWindowsService.resetField("motionBlur.enabled")
        }

        HyprlandDecimalSliderRow {
            visible: root._motionBlur.enabled ?? false
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "shutter_speed"
            title: "Motion blur samples"
            subtitle: "Higher samples look smoother at a GPU cost"
            minValue: 2
            maxValue: 16
            stepSize: 1
            decimals: 0
            value: Number(root._motionBlur.samples ?? 4)
            isOverridden: MatusWindowsService.isOverridden("motionBlur.samples")
            onSliderValueChanged: v => MatusWindowsService.patch({
                    motionBlur: {
                        samples: Math.round(v)
                    }
                }, true)
            onResetClicked: MatusWindowsService.resetField("motionBlur.samples")
        }
    }

    // Wobble
    HubSectionHeader {
        text: "Wobble"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        HyprlandToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: !(root._wobble.enabled ?? false)
            iconName: "waves"
            title: "Wobbly windows"
            subtitle: "Spring-mesh deformation when dragging windows"
            checked: root._wobble.enabled ?? false
            isOverridden: MatusWindowsService.isOverridden("wobble.enabled")
            onToggled: MatusWindowsService.patch({
                wobble: {
                    enabled: !(root._wobble.enabled ?? false)
                }
            }, true)
            onResetClicked: MatusWindowsService.resetField("wobble.enabled")
        }

        ColumnLayout {
            visible: root._wobble.enabled ?? false
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "grid_4x4"
                title: "Mesh density"
                subtitle: "Subdivisions across the window mesh"
                minValue: 2
                maxValue: 16
                stepSize: 1
                decimals: 0
                value: Number(root._wobble.mesh ?? 6)
                isOverridden: MatusWindowsService.isOverridden("wobble.mesh")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            mesh: Math.round(v)
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.mesh")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "compress"
                title: "Stiffness"
                subtitle: "Spring tension pulling the window back into shape"
                minValue: 20
                maxValue: 500
                stepSize: 10
                decimals: 0
                value: Number(root._wobble.stiffness ?? 180.0)
                isOverridden: MatusWindowsService.isOverridden("wobble.stiffness")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            stiffness: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.stiffness")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "linear_scale"
                title: "Damping"
                subtitle: "Friction that settles the wobble over time"
                minValue: 2
                maxValue: 60
                stepSize: 1
                decimals: 0
                value: Number(root._wobble.damping ?? 18.0)
                isOverridden: MatusWindowsService.isOverridden("wobble.damping")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            damping: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.damping")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "weight"
                title: "Mass"
                subtitle: "Inertia felt when accelerating windows"
                minValue: 0.2
                maxValue: 5.0
                stepSize: 0.1
                decimals: 1
                value: Number(root._wobble.mass ?? 1.0)
                isOverridden: MatusWindowsService.isOverridden("wobble.mass")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            mass: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.mass")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "flare"
                title: "Intensity"
                subtitle: "Overall amplitude of wobble deformation"
                minValue: 0.1
                maxValue: 3.0
                stepSize: 0.1
                decimals: 1
                value: Number(root._wobble.intensity ?? 1.0)
                isOverridden: MatusWindowsService.isOverridden("wobble.intensity")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            intensity: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.intensity")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "tune"
                title: "Value epsilon"
                subtitle: "Position threshold to stop simulating wobble"
                minValue: 0.0001
                maxValue: 0.05
                stepSize: 0.0005
                decimals: 4
                value: Number(root._wobble.valueEpsilon ?? 0.001)
                isOverridden: MatusWindowsService.isOverridden("wobble.valueEpsilon")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            valueEpsilon: v
                        }
                    }, false)
                onResetClicked: MatusWindowsService.resetField("wobble.valueEpsilon")
            }

            HyprlandDecimalSliderRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                iconName: "speed"
                title: "Velocity epsilon"
                subtitle: "Velocity threshold to settle wobble simulation"
                minValue: 0.0001
                maxValue: 0.05
                stepSize: 0.0005
                decimals: 4
                value: Number(root._wobble.velocityEpsilon ?? 0.001)
                isOverridden: MatusWindowsService.isOverridden("wobble.velocityEpsilon")
                onSliderValueChanged: v => MatusWindowsService.patch({
                        wobble: {
                            velocityEpsilon: v
                        }
                    }, true)
                onResetClicked: MatusWindowsService.resetField("wobble.velocityEpsilon")
            }
        }
    }
}

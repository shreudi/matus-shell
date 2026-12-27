pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Sliders
import qs.Components.Visual
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Devices.Components

// Hub Input devices subpage configuring cursor, mouse, touchpad, and keyboard via matus daemon.
HubPageBase {
    id: root

    readonly property var _cursor: MatusInputService.cursor ?? ({})
    readonly property var _mouse: MatusInputService.mouse ?? ({})
    readonly property var _touchpad: MatusInputService.touchpad ?? ({})
    readonly property var _keyboard: MatusInputService.keyboard ?? ({})
    readonly property var _activeTheme: MatusInputService.themeById(root._cursor.theme || "")
    readonly property bool _overrideActive: MatusInputService.overrideActive
    readonly property var _activeLayouts: (root._keyboard.layouts && root._keyboard.layouts.length > 0) ? root._keyboard.layouts : ["us"]

    readonly property var _sizePresets: {
        const base = [16, 20, 24, 28, 32, 40, 48, 64]
        const cur = Math.round(root._cursor.size ?? 24)
        if (cur > 0 && base.indexOf(cur) === -1) {
            const copy = base.slice()
            copy.push(cur)
            copy.sort((a, b) => a - b)
            return copy
        }
        return base
    }

    readonly property var _accelOptions: [
        {
            label: "Adaptive",
            value: "adaptive"
        },
        {
            label: "Flat",
            value: "flat"
        }
    ]

    readonly property var _switchOptions: [
        {
            label: "None",
            value: ""
        },
        {
            label: "Alt + Shift",
            value: "grp:alt_shift_toggle"
        },
        {
            label: "Super + Space",
            value: "grp:win_space_toggle"
        },
        {
            label: "Ctrl + Shift",
            value: "grp:ctrl_shift_toggle"
        },
        {
            label: "Caps Lock",
            value: "grp:caps_toggle"
        }
    ]

    title: "Input Devices"
    isSubPage: true

    Component.onCompleted: {
        MatusInputService.refresh()
        MatusInputService.loadCursorThemes(false)
        MatusInputService.loadXkbLayouts(false)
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
                    text: "Input overrides require Matushell's Hyprland Lua config"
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

            DeviceMetaPill {
                Layout.alignment: Qt.AlignVCenter
                tone: root.tone
                iconName: "terminal"
                text: "matus setup"
                mono: true
            }
        }
    }

    // Daemon error banner
    MatusConnectedRect {
        visible: MatusInputService.error !== ""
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
                text: MatusInputService.error
                color: Theming.errorContainerOn
                size: Math.round(13 * Theming.fontMultiplier)
                wrapMode: Text.WordWrap
            }

            MatusButton {
                text: "Retry"
                size: MatusButton.Size.XS
                tone: root.tone
                onClicked: MatusInputService.refresh()
            }
        }
    }

    // Section 1: Cursor
    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // Permanent hero preview card
        InputCursorPreview {
            Layout.fillWidth: true
            first: true
            last: false
            tone: root.tone
            activeTheme: root._activeTheme
            themeId: root._cursor.theme || ""
            cursorSize: Math.round(root._cursor.size ?? 24)
            hasOverrides: MatusInputService.hasOverrides
            onResetRequested: MatusInputService.resetToDefaults()
        }

        // Theme picker grid
        InputThemePicker {
            Layout.fillWidth: true
            first: false
            last: false
            tone: root.tone
            themes: MatusInputService.cursorThemes
            activeThemeId: root._cursor.theme || ""
            loading: MatusInputService.loadingThemes
            onThemeSelected: themeId => MatusInputService.applyCursor({
                    theme: themeId
                }, true)
        }

        // Cursor size preset chips
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            implicitHeight: sizeCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: sizeCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        Layout.fillWidth: true
                        icon: "straighten"
                        shape: MaterialShape.Shape.Cookie4Sided
                        title: "Size"
                        subtitle: "Cursor size in pixels"
                        tone: root.tone
                    }

                    MatusResetButton {
                        Layout.alignment: Qt.AlignVCenter
                        tone: root.tone
                        isModified: Math.round(cursorSizeSlider.value) !== 24
                        onClicked: MatusInputService.applyCursor({
                            size: 24
                        }, true)
                    }

                    MatusChip {
                        Layout.alignment: Qt.AlignVCenter
                        tone: root.tone
                        clickable: false
                        size: MatusChip.Size.S
                        customColor: root.tone.bg
                        customTextColor: root.tone.on
                        text: Math.round(cursorSizeSlider.value) + " px"
                        textAlignment: Text.AlignHCenter
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    Repeater {
                        model: root._sizePresets

                        MatusButton {
                            required property int modelData
                            readonly property bool chosen: Math.round(root._cursor.size ?? 24) === modelData

                            text: modelData + " px"
                            textAlignment: Text.AlignHCenter
                            size: MatusButton.Size.S
                            tone: root.tone
                            active: chosen
                            onClicked: {
                                if (!chosen) {
                                    MatusInputService.applyCursor({
                                        size: modelData
                                    }, true)
                                }
                            }
                        }
                    }
                }

                MatusSlider {
                    id: cursorSizeSlider

                    Layout.fillWidth: true
                    tone: root.tone
                    variant: MatusSlider.Variant.S
                    from: 12
                    to: 64
                    stepSize: 1
                    onPressedChanged: {
                        if (!pressed) {
                            const next = Math.round(cursorSizeSlider.value)
                            if (next !== Math.round(root._cursor.size ?? 24)) {
                                MatusInputService.applyCursor({
                                    size: next
                                }, true)
                            }
                        }
                    }

                    Binding {
                        target: cursorSizeSlider
                        property: "value"
                        value: Math.round(root._cursor.size ?? 24)
                        when: !cursorSizeSlider.pressed
                        delayed: true
                    }
                }
            }
        }

        // Hide cursor when idle slider
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            implicitHeight: idleCol.implicitHeight + Math.round(18 * Theming.paddingMultiplier)

            Column {
                id: idleCol

                y: Math.round(6 * Theming.paddingMultiplier)
                width: parent.width
                spacing: Math.round(6 * Theming.spacingMultiplier)

                Item {
                    width: parent.width
                    height: Math.max(Theming.iconCircleSize, idleRowLayout.implicitHeight)
                    implicitHeight: height

                    MatusRowLayout {
                        id: idleRowLayout

                        anchors.fill: parent
                        tone: root.tone
                        iconName: "visibility_off"
                        title: "Hide when idle"
                        subtitle: "Hide the pointer after inactivity"
                        active: true
                        showIcon: true
                        rightChildren: [
                            MatusResetButton {
                                tone: root.tone
                                isModified: Math.round(idleSlider.value) !== 0
                                onClicked: MatusInputService.applyCursor({
                                    inactiveTimeout: 0
                                }, true)
                            },
                            MatusChip {
                                tone: root.tone
                                clickable: false
                                size: MatusChip.Size.S
                                customColor: root.tone.bg
                                customTextColor: root.tone.on
                                text: Math.round(idleSlider.value) === 0 ? "Never" : (Math.round(idleSlider.value) + " s")
                                textAlignment: Text.AlignHCenter
                            }
                        ]
                    }
                }

                MatusSlider {
                    id: idleSlider

                    x: Theming.spacingLg
                    width: parent.width - (Theming.spacingLg * 2)
                    tone: root.tone
                    variant: MatusSlider.Variant.S
                    from: 0
                    to: 30
                    stepSize: 1
                    onMoved: MatusInputService.applyCursor({
                        inactiveTimeout: Math.round(idleSlider.value)
                    }, false)

                    Binding {
                        target: idleSlider
                        property: "value"
                        value: root._cursor.inactiveTimeout ?? 0
                        when: !idleSlider.pressed
                        delayed: true
                    }
                }
            }
        }
    }

    // Section 2: Mouse
    HubSectionHeader {
        text: "Mouse"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // Sensitivity slider (-1.0 to 1.0, step 0.05)
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            implicitHeight: sensCol.implicitHeight + Math.round(18 * Theming.paddingMultiplier)

            Column {
                id: sensCol

                y: Math.round(6 * Theming.paddingMultiplier)
                width: parent.width
                spacing: Math.round(6 * Theming.spacingMultiplier)

                Item {
                    width: parent.width
                    height: Math.max(Theming.iconCircleSize, sensRowLayout.implicitHeight)
                    implicitHeight: height

                    MatusRowLayout {
                        id: sensRowLayout

                        anchors.fill: parent
                        tone: root.tone
                        iconName: "speed"
                        title: "Sensitivity"
                        subtitle: "0 leaves the mouse at its own speed"
                        active: true
                        showIcon: true
                        rightChildren: [
                            MatusResetButton {
                                tone: root.tone
                                isModified: Math.abs(sensSlider.value) > 0.001
                                onClicked: MatusInputService.applyMouse({
                                    sensitivity: 0.0
                                }, true)
                            },
                            MatusChip {
                                tone: root.tone
                                clickable: false
                                size: MatusChip.Size.S
                                customColor: root.tone.bg
                                customTextColor: root.tone.on
                                text: Number(sensSlider.value).toFixed(2)
                                textAlignment: Text.AlignHCenter
                            }
                        ]
                    }
                }

                MatusSlider {
                    id: sensSlider

                    x: Theming.spacingLg
                    width: parent.width - (Theming.spacingLg * 2)
                    tone: root.tone
                    variant: MatusSlider.Variant.S
                    from: -1.0
                    to: 1.0
                    stepSize: 0.05
                    onMoved: MatusInputService.applyMouse({
                        sensitivity: Math.round(sensSlider.value * 100) / 100
                    }, false)

                    Binding {
                        target: sensSlider
                        property: "value"
                        value: root._mouse.sensitivity ?? 0.0
                        when: !sensSlider.pressed
                        delayed: true
                    }
                }
            }
        }

        // Pointer acceleration selector
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            implicitHeight: accelCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: accelCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                HubIllustratorHeader {
                    icon: "trending_up"
                    shape: MaterialShape.Shape.Clover4Leaf
                    title: "Pointer acceleration"
                    subtitle: "Controls how fast pointer speed ramps with movement"
                    tone: root.tone
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    Repeater {
                        model: root._accelOptions

                        MatusButton {
                            required property var modelData
                            readonly property bool chosen: (root._mouse.accelProfile || "adaptive") === modelData.value

                            text: modelData.label
                            textAlignment: Text.AlignHCenter
                            size: MatusButton.Size.S
                            tone: root.tone
                            active: chosen
                            onClicked: {
                                if (!chosen) {
                                    MatusInputService.applyMouse({
                                        accelProfile: modelData.value
                                    }, true)
                                }
                            }
                        }
                    }
                }
            }
        }

        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "swap_vert"
            title: "Natural scrolling"
            subtitle: "The page follows your finger, like on a phone"
            checked: root._mouse.naturalScroll ?? false
            onToggled: MatusInputService.applyMouse({
                naturalScroll: !(root._mouse.naturalScroll ?? false)
            }, true)
        }

        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "front_hand"
            title: "Left-handed"
            subtitle: "Swaps the left and right buttons"
            checked: root._mouse.leftHanded ?? false
            onToggled: MatusInputService.applyMouse({
                leftHanded: !(root._mouse.leftHanded ?? false)
            }, true)
        }
    }

    // Section 3: Touchpad (only visible when a touchpad is detected)
    HubSectionHeader {
        visible: MatusInputService.hasTouchpad
        text: "Touchpad"
    }

    ColumnLayout {
        visible: MatusInputService.hasTouchpad
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            iconName: "touch_app"
            title: "Tap to click"
            subtitle: "Tap the touchpad surface to register a click"
            checked: root._touchpad.tapToClick ?? true
            onToggled: MatusInputService.applyTouchpad({
                tapToClick: !(root._touchpad.tapToClick ?? true)
            }, true)
        }

        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "swap_vert"
            title: "Natural scrolling"
            subtitle: "The page follows your fingers when scrolling"
            checked: root._touchpad.naturalScroll ?? true
            onToggled: MatusInputService.applyTouchpad({
                naturalScroll: !(root._touchpad.naturalScroll ?? true)
            }, true)
        }

        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "do_not_touch"
            title: "Disable while typing"
            subtitle: "Ignore the touchpad while typing"
            checked: root._touchpad.disableWhileTyping ?? true
            onToggled: MatusInputService.applyTouchpad({
                disableWhileTyping: !(root._touchpad.disableWhileTyping ?? true)
            }, true)
        }

        // Scroll factor slider (0.2 to 3.0, step 0.1)
        MatusConnectedRect {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            implicitHeight: scrollCol.implicitHeight + Math.round(18 * Theming.paddingMultiplier)

            Column {
                id: scrollCol

                y: Math.round(6 * Theming.paddingMultiplier)
                width: parent.width
                spacing: Math.round(6 * Theming.spacingMultiplier)

                Item {
                    width: parent.width
                    height: Math.max(Theming.iconCircleSize, scrollRowLayout.implicitHeight)
                    implicitHeight: height

                    MatusRowLayout {
                        id: scrollRowLayout

                        anchors.fill: parent
                        tone: root.tone
                        iconName: "height"
                        title: "Scroll factor"
                        subtitle: "Adjust touchpad scrolling speed"
                        active: true
                        showIcon: true
                        rightChildren: [
                            MatusResetButton {
                                tone: root.tone
                                isModified: Math.abs(scrollSlider.value - 1.0) > 0.001
                                onClicked: MatusInputService.applyTouchpad({
                                    scrollFactor: 1.0
                                }, true)
                            },
                            MatusChip {
                                tone: root.tone
                                clickable: false
                                size: MatusChip.Size.S
                                customColor: root.tone.bg
                                customTextColor: root.tone.on
                                text: Number(scrollSlider.value).toFixed(1) + "×"
                                textAlignment: Text.AlignHCenter
                            }
                        ]
                    }
                }

                MatusSlider {
                    id: scrollSlider

                    x: Theming.spacingLg
                    width: parent.width - (Theming.spacingLg * 2)
                    tone: root.tone
                    variant: MatusSlider.Variant.S
                    from: 0.2
                    to: 3.0
                    stepSize: 0.1
                    onMoved: MatusInputService.applyTouchpad({
                        scrollFactor: Math.round(scrollSlider.value * 10) / 10
                    }, false)

                    Binding {
                        target: scrollSlider
                        property: "value"
                        value: root._touchpad.scrollFactor ?? 1.0
                        when: !scrollSlider.pressed
                        delayed: true
                    }
                }
            }
        }
    }

    // Section 4: Keyboard
    HubSectionHeader {
        text: "Keyboard"
    }

    ColumnLayout {
        enabled: root._overrideActive
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // Multi-layout picker (up to 4 layouts)
        InputLayoutPicker {
            Layout.fillWidth: true
            first: true
            last: false
            tone: root.tone
            activeLayouts: root._activeLayouts
            availableLayouts: MatusInputService.xkbLayouts
            loading: MatusInputService.loadingLayouts
            onLayoutsChanged: nextLayouts => MatusInputService.applyKeyboard({
                    layouts: nextLayouts
                }, true)
        }

        // Layout switch shortcut (only shown with > 1 layout)
        MatusConnectedRect {
            visible: root._activeLayouts.length > 1
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            implicitHeight: switchCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

            ColumnLayout {
                id: switchCol

                anchors.fill: parent
                anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                HubIllustratorHeader {
                    icon: "swap_horiz"
                    shape: MaterialShape.Shape.Cookie6Sided
                    title: "Switch shortcut"
                    subtitle: "Key combination to cycle between active layouts"
                    tone: root.tone
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    Repeater {
                        model: root._switchOptions

                        MatusButton {
                            required property var modelData
                            readonly property bool chosen: (root._keyboard.switchOption || "") === modelData.value

                            text: modelData.label
                            textAlignment: Text.AlignHCenter
                            size: MatusButton.Size.S
                            tone: root.tone
                            active: chosen
                            onClicked: {
                                if (!chosen) {
                                    MatusInputService.applyKeyboard({
                                        switchOption: modelData.value
                                    }, true)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Delay before repeating (150 to 1000 ms, step 25)
        MatusSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "timer"
            title: "Delay before repeating"
            subtitle: "Wait time before a held key starts repeating"
            minValue: 150
            maxValue: 1000
            stepSize: 25
            unit: " ms"
            defaultValue: 250
            value: Math.round(root._keyboard.repeatDelay ?? 250)
            onSliderValueChanged: v => MatusInputService.applyKeyboard({
                    repeatDelay: v
                }, false)
            onResetClicked: MatusInputService.applyKeyboard({
                repeatDelay: 250
            }, true)
        }

        // Repeats per second (10 to 100 /s, step 1)
        MatusSliderRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: false
            iconName: "fast_forward"
            title: "Repeats per second"
            subtitle: "How quickly a held key repeats"
            minValue: 10
            maxValue: 100
            stepSize: 1
            unit: " /s"
            defaultValue: 35
            value: Math.round(root._keyboard.repeatRate ?? 35)
            onSliderValueChanged: v => MatusInputService.applyKeyboard({
                    repeatRate: v
                }, false)
            onResetClicked: MatusInputService.applyKeyboard({
                repeatRate: 35
            }, true)
        }

        // Num Lock on at startup
        MatusToggleRow {
            Layout.fillWidth: true
            tone: root.tone
            first: false
            last: true
            iconName: "pin"
            title: "Num Lock on at startup"
            subtitle: "Enable the numeric keypad automatically"
            checked: root._keyboard.numlockByDefault ?? false
            onToggled: MatusInputService.applyKeyboard({
                numlockByDefault: !(root._keyboard.numlockByDefault ?? false)
            }, true)
        }
    }
}

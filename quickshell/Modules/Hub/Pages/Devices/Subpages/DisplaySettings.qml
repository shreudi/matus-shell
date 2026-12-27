pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Devices.Components

// Hub Display & Monitors page with interactive desk layout, live draft apply, and 15s revert guard.
HubPageBase {
    id: root

    property var _draft: []
    property int _selectedIndex: 0
    property bool _showAllResolutions: false
    property bool _awaitingSync: false

    readonly property var _live: MatusMonitorService.monitors
    readonly property bool _supported: MatusMonitorService.supported
    readonly property bool _locked: !root._supported
    readonly property var _confirm: MatusMonitorService.pendingConfirm
    readonly property bool _confirmActive: _confirm?.active ?? false
    readonly property int _confirmSeconds: _confirm?.secondsLeft ?? 0
    readonly property bool _controlsEnabled: root._supported && !root._confirmActive

    readonly property var _m: (root._draft && root._draft.length > 0) ? root._draft[Math.min(root._selectedIndex, root._draft.length - 1)] : null
    readonly property var _resolutions: root._m ? MatusMonitorService.dedupeResolutions(root._m.modes) : []
    readonly property var _visibleResolutions: root._showAllResolutions ? root._resolutions : root._resolutions.filter((s, i) => i < 6 || (s.w === root._m?.w && s.h === root._m?.h))
    readonly property var _rates: root._m ? MatusMonitorService.ratesForResolution(root._m.modes, root._m.w, root._m.h) : []
    readonly property var _scales: root._m ? MatusMonitorService.sharpScales(root._m) : [1]
    readonly property bool _isHdr: (root._m?.preset ?? "srgb") === "hdr" || (root._m?.preset ?? "srgb") === "hdredid"
    readonly property bool _dirty: {
        if (!root._draft || !root._live || root._draft.length !== root._live.length)
            return false
        const liveByName = {}
        for (let i = 0; i < root._live.length; i++) {
            const lm = root._live[i]
            if (lm && lm.name)
                liveByName[lm.name] = MatusMonitorService.toSpec(lm)
        }
        for (let i = 0; i < root._draft.length; i++) {
            const dm = root._draft[i]
            if (!dm || !dm.name)
                continue
            const l = liveByName[dm.name]
            if (!l)
                return true
            const d = MatusMonitorService.toSpec(dm)
            if (d.mode !== l.mode || d.position !== l.position || d.scale !== l.scale || d.transform !== l.transform || d.disabled !== l.disabled || d.mirror !== l.mirror || d.vrr !== l.vrr || d.bitdepth !== l.bitdepth || d.cm !== l.cm || d.sdrBrightness !== l.sdrBrightness || d.sdrSaturation !== l.sdrSaturation)
                return true
        }
        return false
    }

    function _syncFromLive(): void {
        root._draft = MatusMonitorService.cloneMonitors(root._live)
        if (root._selectedIndex >= root._draft.length)
            root._selectedIndex = Math.max(0, root._draft.length - 1)
    }

    function _patchSelected(patch: var): void {
        if (!root._m || !root._controlsEnabled)
            return
        const oldArea = MatusMonitorService.area(root._m)
        const nextMon = Object.assign({}, root._m, patch)
        const newArea = MatusMonitorService.area(nextMon)
        const updated = root._draft.map(o => {
            if (o.name === root._m.name)
                return nextMon
            const a = MatusMonitorService.area(o)
            const copy = Object.assign({}, o)
            if (a.x >= oldArea.x + oldArea.w - 1)
                copy.x = Math.round(copy.x + (newArea.w - oldArea.w))
            else if (a.y >= oldArea.y + oldArea.h - 1)
                copy.y = Math.round(copy.y + (newArea.h - oldArea.h))
            return copy
        })
        root._draft = MatusMonitorService.normalizeOrigin(MatusMonitorService.closeGaps(updated))
    }

    function _pickResolution(size: var): void {
        if (!root._m)
            return
        const at = (root._m.modes || []).filter(x => x.w === size.w && x.h === size.h)
        if (at.length === 0)
            return
        let best = at[0]
        let bestDiff = Math.abs(best.hz - root._m.hz)
        for (let i = 1; i < at.length; i++) {
            const diff = Math.abs(at[i].hz - root._m.hz)
            if (diff < bestDiff) {
                best = at[i]
                bestDiff = diff
            }
        }
        const keepScale = MatusMonitorService.isSharpScale(size.w, size.h, root._m.scale) ? root._m.scale : 1
        root._patchSelected({
            w: size.w,
            h: size.h,
            hz: best.hz,
            scale: keepScale
        })
    }

    function _applyDraft(): void {
        if (!root._dirty || !root._controlsEnabled)
            return
        const specs = root._draft.map(m => MatusMonitorService.toSpec(m))
        MatusMonitorService.applyMonitors(specs)
    }

    function _aspectRatioLabel(w: int, h: int): string {
        if (w <= 0 || h <= 0)
            return ""
        const gcd = (a, b) => b === 0 ? a : gcd(b, a % b)
        const d = gcd(w, h)
        const rw = w / d
        const rh = h / d
        if (rw === 8 && rh === 5)
            return "16:10"
        return rw + ":" + rh
    }

    title: "Display & monitors"
    isSubPage: true
    floatingAction: draftFab
    on_ConfirmActiveChanged: {
        if (root._confirmActive) {
            draftFab.expanded = false
            root._awaitingSync = false
            confirmPopup.show()
        } else {
            if (confirmPopup.isOpen)
                confirmPopup.close()
            // Force sync on the next live state broadcast after Keep / Revert / timeout,
            // since the daemon clears confirmActive before sending the final monitor state.
            root._awaitingSync = true
            root._syncFromLive()
        }
    }

    Component.onCompleted: {
        MatusMonitorService.refresh()
        root._syncFromLive()
        if (root._confirmActive) {
            draftFab.expanded = false
            root._awaitingSync = false
            confirmPopup.show()
        }
    }

    Connections {
        function onMonitorsChanged() {
            // Never overwrite the draft while the confirm modal is open — wait for Keep/Revert/timeout.
            if (root._confirmActive)
                return
            if (root._awaitingSync || !root._dirty) {
                root._awaitingSync = false
                root._syncFromLive()
            }
        }

        target: MatusMonitorService
    }

    // 1. Connected Hero Stack (Desk Canvas + Status Banners + Hardware Summary Strip)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        DisplayCanvas {
            Layout.fillWidth: true
            tone: root.tone
            monitors: root._draft
            selectedIndex: root._selectedIndex
            interactive: root._controlsEnabled
            connectBottom: root._locked || root._m !== null
            opacity: root._locked ? 0.85 : 1.0
            onMonitorSelected: index => {
                root._selectedIndex = index
                root._showAllResolutions = false
            }
            onLayoutChanged: nextMonitors => root._draft = nextMonitors
            onToggleEnabledRequested: (name, enabled) => {
                if (!root._controlsEnabled)
                    return
                const updated = root._draft.map(o => o.name === name ? Object.assign({}, o, {
                        on: enabled,
                        mirror: enabled ? o.mirror : ""
                    }) : o)
                root._draft = MatusMonitorService.normalizeOrigin(MatusMonitorService.closeGaps(updated))
            }
        }

        // Locked-state card when shell-override.lua is not loaded
        MatusConnectedRect {
            visible: root._locked
            Layout.fillWidth: true
            first: false
            last: root._m === null
            tone: root.tone
            color: root.tone.row
            implicitHeight: lockRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)

            RowLayout {
                id: lockRow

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
                        text: "Hyprland display controls are locked"
                        color: root.tone.on
                        size: Math.round(14 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: "Choose Hyprland during setup so shell-override.lua is loaded."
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

        // 2. Hardware summary strip
        DisplayFactsStrip {
            visible: root._m !== null
            Layout.fillWidth: true
            tone: root.tone
            monitor: root._m
            connectTop: true
        }
    }

    // Floating speed-dial FAB for Apply / Discard when draft has unsaved changes
    Item {
        visible: false

        MatusFabMenu {
            id: draftFab

            visible: root._dirty && !root._confirmActive
            tone: root.tone
            iconName: "save"
            model: [
                {
                    label: "Apply changes",
                    icon: "check"
                },
                {
                    label: "Discard changes",
                    icon: "close"
                }
            ]
            onSelected: index => {
                draftFab.expanded = false
                if (index === 0)
                    root._applyDraft()
                else if (index === 1)
                    root._syncFromLive()
            }
        }

        // 15-second auto-revert confirmation modal (built on MatusCenteredModal)
        MatusConfirmPopup {
            id: confirmPopup

            bar: ({
                    "screen": QsWindow.window ? QsWindow.window.screen : Quickshell.screens[0]
                })
            title: "Keep display settings?"
            subtitle: "Reverting automatically in " + root._confirmSeconds + "s"
            description: "Keep these settings to save them to shell-override.lua, or revert to restore your previous display layout."
            confirmLabel: "Keep"
            cancelLabel: "Revert"
            onConfirmed: MatusMonitorService.confirm()
            onCancelled: MatusMonitorService.revert()
        }
    }

    // Monitor configuration groups (legible when locked; no double-dimming inside MatusConnectedRect)
    ColumnLayout {
        visible: root._m !== null && root._m.on
        Layout.fillWidth: true
        enabled: root._controlsEnabled
        opacity: root._locked ? 0.68 : (root._confirmActive ? 0.72 : 1.0)
        spacing: Math.round(2 * Theming.spacingMultiplier)

        // 3. Display mode connected group
        HubSectionHeader {
            text: "Display mode"
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            // Resolution tiles
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: true
                last: false
                implicitHeight: resCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: resCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(12 * Theming.spacingMultiplier)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(10 * Theming.spacingMultiplier)

                        HubIllustratorHeader {
                            Layout.fillWidth: true
                            icon: "aspect_ratio"
                            shape: MaterialShape.Shape.Cookie9Sided
                            title: "Resolution"
                            subtitle: root._m ? ((root._m.inches > 0 ? root._m.inches + "\" panel · " : "") + "First tile is the sharpest") : ""
                            tone: root.tone
                        }

                        MatusButton {
                            visible: root._resolutions.length > 6
                            Layout.alignment: Qt.AlignTop | Qt.AlignRight
                            text: root._showAllResolutions ? "Show less" : ("All " + root._resolutions.length)
                            textAlignment: Text.AlignHCenter
                            size: MatusButton.Size.XS
                            tone: root.tone
                            onClicked: root._showAllResolutions = !root._showAllResolutions
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: Math.round(8 * Theming.spacingMultiplier)
                        rowSpacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: root._visibleResolutions

                            Rectangle {
                                id: modeTile

                                required property var modelData
                                readonly property bool selected: !!(root._m && modelData.w === root._m.w && modelData.h === root._m.h)
                                readonly property real ratio: modelData.h > 0 ? (modelData.w / modelData.h) : 1.77

                                Layout.fillWidth: true
                                implicitHeight: Math.round(74 * Theming.paddingMultiplier)
                                radius: Math.round(16 * Theming.radiusMultiplier)
                                color: modeTile.selected ? root.tone.acc : root.tone.well

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: Math.round(4 * Theming.spacingMultiplier)

                                    // Proportional aspect-ratio frame preview
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        width: Math.round(Math.min(40, 22 * modeTile.ratio) * Theming.paddingMultiplier)
                                        height: Math.round(22 * Theming.paddingMultiplier)
                                        radius: Math.round(4 * Theming.radiusMultiplier)
                                        color: modeTile.selected ? Theming.withAlpha(root.tone.accOn, 0.9) : Theming.withAlpha(root.tone.on, 0.18)
                                    }

                                    MatusText {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modeTile.modelData.w + " × " + modeTile.modelData.h
                                        color: modeTile.selected ? root.tone.accOn : root.tone.on
                                        size: Math.round(12 * Theming.fontMultiplier)
                                        weight: MatusText.Weight.DemiBold
                                    }

                                    MatusText {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root._aspectRatioLabel(modeTile.modelData.w, modeTile.modelData.h) + " · " + Math.round(modeTile.modelData.top) + " Hz"
                                        color: modeTile.selected ? Theming.withAlpha(root.tone.accOn, 0.85) : root.tone.onVariant
                                        size: Math.round(10 * Theming.fontMultiplier)
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!modeTile.selected)
                                            root._pickResolution(modeTile.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Refresh rate visualizer + pills
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                implicitHeight: hzCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: hzCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(12 * Theming.spacingMultiplier)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(12 * Theming.spacingMultiplier)

                        HubIllustratorHeader {
                            Layout.fillWidth: true
                            icon: "speed"
                            shape: MaterialShape.Shape.Cookie6Sided
                            title: "Refresh rate"
                            subtitle: "Half a second below, one line for every picture"
                            tone: root.tone
                        }

                        // Right-aligned expressive Hz readout
                        Row {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: Math.round(3 * Theming.spacingMultiplier)

                            MatusText {
                                id: hzReadout

                                text: root._m ? MatusMonitorService.formatRate(root._m.hz, root._rates) : ""
                                color: root.tone.acc
                                size: Math.round(24 * Theming.fontMultiplier)
                                weight: MatusText.Weight.Bold
                                axes: Theming.fontAxesBold
                                font.features: ({
                                        "tnum": 1
                                    })
                            }

                            MatusText {
                                anchors.baseline: hzReadout.baseline
                                text: "Hz"
                                color: Theming.withAlpha(root.tone.acc, 0.78)
                                size: Math.round(13 * Theming.fontMultiplier)
                                weight: MatusText.Weight.DemiBold
                            }
                        }
                    }

                    DisplayRateVisualizer {
                        Layout.fillWidth: true
                        tone: root.tone
                        hz: root._m?.hz ?? 60
                        tickColor: root.tone.acc
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: root._rates

                            MatusButton {
                                required property real modelData
                                readonly property bool chosen: !!(root._m && Math.abs(modelData - root._m.hz) < 0.02)

                                text: MatusMonitorService.formatRate(modelData, root._rates) + " Hz"
                                textAlignment: Text.AlignHCenter
                                size: MatusButton.Size.S
                                tone: root.tone
                                active: chosen
                                onClicked: {
                                    if (!chosen)
                                        root._patchSelected({
                                            hz: modelData
                                        })
                                }
                            }
                        }
                    }
                }
            }

            // Sharp scale pills
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                implicitHeight: scaleCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: scaleCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        icon: "straighten"
                        shape: MaterialShape.Shape.Cookie4Sided
                        title: "Scale"
                        subtitle: {
                            if (!root._m)
                                return ""
                            const a = MatusMonitorService.area(root._m)
                            return "Logical workspace: " + Math.round(a.w) + " × " + Math.round(a.h) + " (sharp integer scaling)"
                        }
                        tone: root.tone
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: root._scales

                            MatusButton {
                                required property real modelData
                                readonly property bool chosen: !!(root._m && Math.abs(modelData - root._m.scale) < 0.01)

                                text: Math.round(modelData * 100) + "%"
                                textAlignment: Text.AlignHCenter
                                size: MatusButton.Size.S
                                tone: root.tone
                                active: chosen
                                onClicked: {
                                    if (!chosen)
                                        root._patchSelected({
                                            scale: modelData
                                        })
                                }
                            }
                        }
                    }
                }
            }

            // Rotation 4-way pills
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                implicitHeight: rotCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: rotCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        icon: "screen_rotation"
                        shape: MaterialShape.Shape.Clover4Leaf
                        title: "Rotation"
                        subtitle: "Orientation transform for this display"
                        tone: root.tone
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: ["Upright", "90°", "180°", "270°"]

                            MatusButton {
                                required property string modelData
                                required property int index
                                readonly property bool chosen: ((root._m?.transform ?? 0) % 4) === index

                                text: modelData
                                textAlignment: Text.AlignHCenter
                                size: MatusButton.Size.S
                                tone: root.tone
                                active: chosen
                                onClicked: {
                                    if (!chosen)
                                        root._patchSelected({
                                            transform: index
                                        })
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. Picture & colour connected group
        HubSectionHeader {
            text: "Picture & colour"
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * Theming.spacingMultiplier)

            // Adaptive Sync (VRR)
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: true
                last: false
                implicitHeight: vrrCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: vrrCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        icon: "sync"
                        shape: MaterialShape.Shape.Cookie12Sided
                        title: "Adaptive sync (VRR)"
                        subtitle: (root._m?.canSync ?? false) ? "Matches display refresh rate to reduce tearing and stutter" : "Not reported as supported on this display and cable"
                        tone: root.tone
                    }

                    Flow {
                        visible: root._m?.canSync ?? false
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: ["Off", "Always", "Fullscreen only"]

                            MatusButton {
                                required property string modelData
                                required property int index
                                readonly property bool chosen: (root._m?.vrr ?? 0) === index

                                text: modelData
                                textAlignment: Text.AlignHCenter
                                size: MatusButton.Size.S
                                tone: root.tone
                                active: chosen
                                onClicked: root._patchSelected({
                                    vrr: index
                                })
                            }
                        }
                    }
                }
            }

            // 10-bit colour toggle
            MatusToggleRow {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "gradient"
                title: "10-bit colour"
                subtitle: "Smoother gradients when supported by display and cable"
                checked: root._m?.deep ?? false
                onToggled: root._patchSelected({
                    deep: !(root._m?.deep ?? false)
                })
            }

            // HDR toggle (auto-enables 10-bit and cm = "hdr")
            MatusToggleRow {
                visible: root._m?.canHdr ?? false
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "hdr_on"
                title: "HDR"
                subtitle: "High dynamic range highlights. Automatically turns on 10-bit colour."
                checked: root._isHdr
                onToggled: {
                    if (root._isHdr) {
                        root._patchSelected({
                            preset: "srgb"
                        })
                    } else {
                        root._patchSelected({
                            deep: true,
                            preset: "hdr"
                        })
                    }
                }
            }

            // Color management preset pills
            MatusConnectedRect {
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: !root._isHdr
                implicitHeight: cmCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

                ColumnLayout {
                    id: cmCol

                    anchors.fill: parent
                    anchors.margins: Math.round(16 * Theming.paddingMultiplier)
                    spacing: Math.round(10 * Theming.spacingMultiplier)

                    HubIllustratorHeader {
                        icon: "palette"
                        shape: MaterialShape.Shape.Flower
                        title: "Colour management"
                        subtitle: "Color space preset reported to Hyprland"
                        tone: root.tone
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        Repeater {
                            model: (root._m?.canHdr ?? false) ? ["srgb", "wide", "edid", "hdr", "hdredid"] : ["srgb", "wide", "edid"]

                            MatusButton {
                                required property string modelData
                                readonly property bool chosen: (root._m?.preset ?? "srgb") === modelData

                                text: modelData
                                textAlignment: Text.AlignHCenter
                                size: MatusButton.Size.XS
                                tone: root.tone
                                active: chosen
                                onClicked: root._patchSelected({
                                    preset: modelData
                                })
                            }
                        }
                    }
                }
            }

            // SDR brightness and saturation sliders (unlocked in HDR mode)
            MatusSliderRow {
                visible: root._isHdr
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: false
                iconName: "wb_sunny"
                title: "SDR brightness"
                subtitle: "Brightness level for standard content inside HDR mode"
                value: Math.round((root._m?.sdrBrightness ?? 1) * 100)
                minValue: 50
                maxValue: 200
                stepSize: 5
                unit: "%"
                onSliderValueChanged: val => root._patchSelected({
                        sdrBrightness: val / 100
                    })
            }

            MatusSliderRow {
                visible: root._isHdr
                Layout.fillWidth: true
                tone: root.tone
                first: false
                last: true
                iconName: "palette"
                title: "SDR-in-HDR saturation"
                subtitle: "Saturation multiplier for SDR windows while HDR is active"
                value: Math.round((root._m?.sdrSaturation ?? 1) * 100)
                minValue: 50
                maxValue: 200
                stepSize: 5
                unit: "%"
                onSliderValueChanged: val => root._patchSelected({
                        sdrSaturation: val / 100
                    })
            }
        }
    }

    // 5. Brightness & Night Light (always unlocked, at the bottom)
    HubSectionHeader {
        text: "Brightness & warmth"
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        MatusSliderRow {
            visible: MatusDisplayService.available
            Layout.fillWidth: true
            tone: root.tone
            first: true
            last: false
            iconName: "brightness_6"
            title: "Brightness"
            subtitle: MatusDisplayService.backend !== "none" ? ("Controlled via " + MatusDisplayService.backend) : ""
            value: Math.round(MatusDisplayService.brightness)
            minValue: 1
            maxValue: 100
            stepSize: 1
            unit: "%"
            onSliderValueChanged: newValue => {
                MatusDisplayService.suppressOsd()
                MatusDisplayService.setBrightness(newValue)
            }
        }

        HubNavRow {
            Layout.fillWidth: true
            tone: root.tone
            first: !MatusDisplayService.available
            last: true
            iconName: "nightlight"
            title: "Night light"
            subtitle: MatusNightLightService.enabled ? "Warm colour temperature active" : "Reduce blue light in the evening"
            onClicked: root.hubState.openRoute("services/night-light")
        }
    }
}

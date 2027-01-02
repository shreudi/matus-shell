pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Modules.Hub.Components

// Adaptive per-widget border (Material/Wallpaper/Blur) or Liquid Glass rim controls
ColumnLayout {
    id: root

    required property var configNode
    property string logLabel: "Widget"
    property var tone: null
    property bool last: false
    property bool showRimControls: true
    property bool connectTop: true

    readonly property string _normalizedStyle: MatusWidgetRegistry.normalizeWidgetStyle(root.configNode ? root.configNode.style : "material")
    readonly property bool _isLiquid: root._normalizedStyle === "liquid"
    readonly property bool _compactGrid: root.width > 0 && root.width < Math.round(580 * Theming.paddingMultiplier)

    readonly property var _borderColorRoles: MatusWidgetRegistry.widgetBorderColorRoles
    readonly property var _borderNode: root.configNode ? root.configNode.border : null
    readonly property var _liquidNode: root.configNode ? root.configNode.liquidGlass : null
    readonly property bool _showBorders: (root._borderNode && root._borderNode.enabled !== undefined) ? Boolean(root._borderNode.enabled) : false
    readonly property int _borderWidth: (root._borderNode && root._borderNode.width !== undefined) ? Math.max(1, Math.min(4, Math.round(root._borderNode.width))) : 2
    readonly property real _borderOpacity: (root._borderNode && root._borderNode.opacity !== undefined) ? root._borderNode.opacity : 0.3
    readonly property string _borderColorRole: {
        var raw = (root._borderNode && root._borderNode.color !== undefined) ? root._borderNode.color : "primary"
        return MatusWidgetRegistry.isExplicitBorderColorRole(raw) ? raw : "primary"
    }

    readonly property string _liquidPreset: (root._liquidNode && root._liquidNode.preset !== undefined) ? root._liquidNode.preset : "liquid"
    readonly property bool _rimEnabled: (root._liquidNode && root._liquidNode.rimEnabled !== undefined) ? Boolean(root._liquidNode.rimEnabled) : true
    readonly property string _rimStyle: (root._liquidNode && root._liquidNode.rimStyle !== undefined) ? root._liquidNode.rimStyle : "specular"
    readonly property int _rimWidth: (root._liquidNode && root._liquidNode.rimWidth !== undefined) ? Math.max(1, Math.min(3, Math.round(root._liquidNode.rimWidth))) : 1
    readonly property real _rimStrength: (root._liquidNode && root._liquidNode.rimStrength !== undefined) ? root._liquidNode.rimStrength : 1.0
    readonly property string _rimColor: (root._liquidNode && root._liquidNode.rimColor !== undefined) ? root._liquidNode.rimColor : "white"

    function _setSubNodeValue(subNode: var, key: string, nextValue: var, logName: string) {
        if (!subNode)
            return
        var prevValue = subNode[key]
        if (typeof prevValue === "number" && typeof nextValue === "number") {
            if (Math.abs(prevValue - nextValue) < 0.001)
                return
        } else if (prevValue === nextValue) {
            return
        }
        if (MatusEditMode.active) {
            MatusEditMode.historyPush({
                undo: () => {
                    subNode[key] = prevValue
                },
                redo: () => {
                    subNode[key] = nextValue
                }
            })
        }
        subNode[key] = nextValue
        MatusLogger.log("Set", root.logLabel + " " + logName + ": " + nextValue)
    }

    spacing: Math.round(2 * Theming.spacingMultiplier)

    // Border toggle (Material / Wallpaper / Blur)
    MatusToggleRow {
        Layout.fillWidth: true
        visible: !root._isLiquid
        first: !root.connectTop
        last: !root._showBorders
        tone: root.tone
        iconName: "border_outer"
        title: "Enable borders"
        subtitle: "Flat frame border for Material, Wallpaper, and Blur"
        active: root._showBorders
        checked: root._showBorders
        onToggled: root._setSubNodeValue(root._borderNode, "enabled", !root._showBorders, "show borders")
    }

    // Border thickness stepper
    MatusStepperRow {
        Layout.fillWidth: true
        visible: !root._isLiquid && root._showBorders
        first: false
        last: false
        tone: root.tone
        iconName: "line_weight"
        title: "Border thickness"
        subtitle: "Outer widget frame width (1–4 px)"
        from: 1
        to: 4
        stepSize: 1
        suffix: " px"
        defaultValue: 2
        value: root._borderWidth
        onValueModified: function (newValue) {
            root._setSubNodeValue(root._borderNode, "width", Math.max(1, Math.min(4, Math.round(newValue))), "border width")
        }
        onResetClicked: root._setSubNodeValue(root._borderNode, "width", 2, "border width")
    }

    // Border opacity stepper
    MatusStepperRow {
        Layout.fillWidth: true
        visible: !root._isLiquid && root._showBorders
        first: false
        last: false
        tone: root.tone
        iconName: "opacity"
        title: "Border opacity"
        subtitle: "Transparency of the widget border outline"
        from: 0
        to: 100
        stepSize: 10
        suffix: "%"
        defaultValue: 30
        value: Math.round(root._borderOpacity * 100)
        onValueModified: function (newValue) {
            root._setSubNodeValue(root._borderNode, "opacity", Math.round(newValue) / 100, "border opacity")
        }
        onResetClicked: root._setSubNodeValue(root._borderNode, "opacity", 0.3, "border opacity")
    }

    // Border colour swatch grid
    HubColorRoleGrid {
        Layout.fillWidth: true
        visible: !root._isLiquid && root._showBorders
        first: false
        last: true
        tone: root.tone
        title: "Border colour"
        roles: root._borderColorRoles
        activeRole: root._borderColorRole
        resolveColor: role => Theming.resolveShellBorderColor(role)
        onRoleSelected: function (role) {
            MatusSoundService.playUi("ui-click")
            root._setSubNodeValue(root._borderNode, "color", role, "border colour")
        }
    }

    // Liquid Glass preset and specular rim controls
    HubLiquidGlassControls {
        Layout.fillWidth: true
        visible: root._isLiquid
        tone: root.tone
        compactGrid: root._compactGrid
        connectTop: true
        cardTopMargin: 0
        showRimSection: root.showRimControls
        preset: root._liquidPreset
        rimEnabled: root._rimEnabled
        rimStyle: root._rimStyle
        rimWidth: root._rimWidth
        rimStrength: root._rimStrength
        rimColor: root._rimColor
        onPresetSelected: function (value) {
            root._setSubNodeValue(root._liquidNode, "preset", value, "glass preset")
        }
        onRimEnabledToggled: function (enabled) {
            root._setSubNodeValue(root._liquidNode, "rimEnabled", enabled, "specular rim")
        }
        onRimStyleSelected: function (value) {
            root._setSubNodeValue(root._liquidNode, "rimStyle", value, "rim style")
        }
        onRimWidthModified: function (width) {
            root._setSubNodeValue(root._liquidNode, "rimWidth", width, "rim width")
        }
        onRimStrengthModified: function (strength) {
            root._setSubNodeValue(root._liquidNode, "rimStrength", strength, "rim strength")
        }
        onRimColorSelected: function (role) {
            MatusSoundService.playUi("ui-click")
            root._setSubNodeValue(root._liquidNode, "rimColor", role, "rim colour")
        }
    }
}

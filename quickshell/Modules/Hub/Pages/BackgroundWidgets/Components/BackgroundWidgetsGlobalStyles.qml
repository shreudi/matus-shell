pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub.Components

// Shared global style preset and border customization controls for background widgets
ColumnLayout {
    id: root

    property var tone: null

    readonly property var _globalStyleModel: MatusWidgetRegistry.widgetStyleModel.concat([
        {
            "text": "Custom",
            "value": "custom"
        }
    ])
    readonly property var _borderColorRoles: MatusWidgetRegistry.widgetBorderColorRoles
    readonly property bool _bordersEnabled: MatusConfig.backgroundWidgets.showBorders
    readonly property string _activeBorderColorRole: MatusWidgetRegistry.isExplicitBorderColorRole(MatusConfig.backgroundWidgets.borderColorRole) ? MatusConfig.backgroundWidgets.borderColorRole : "primary"

    // Holds the selector on the target preset while batch config writes land,
    // so the highlight does not flap through "Custom" after intermediate writes.
    property bool _applyingGlobalStyle: false
    property int _pendingGlobalStyleIndex: 0

    function _styledNodes() {
        var bw = MatusConfig.backgroundWidgets
        return [bw.clock.cookie, bw.clock.shape, bw.clock.oval, bw.clock.stackedCard, bw.clock.world, bw.weather.card, bw.weather.pill, bw.weather.sun, bw.weather.widget, bw.calendar, bw.todo, bw.notes, bw.timers, bw.resources, bw.expressiveResources, bw.usercard, bw.media]
    }

    function _globalStyleIndex(): int {
        if (root._applyingGlobalStyle)
            return root._pendingGlobalStyleIndex
        var nodes = root._styledNodes()
        var first = MatusWidgetRegistry.normalizeWidgetStyle(nodes[0].style)
        for (var i = 1; i < nodes.length; i++) {
            if (MatusWidgetRegistry.normalizeWidgetStyle(nodes[i].style) !== first)
                return root._globalStyleModel.length - 1
        }
        for (var j = 0; j < root._globalStyleModel.length; j++) {
            if (root._globalStyleModel[j].value === first)
                return j
        }
        return root._globalStyleModel.length - 1
    }

    function _writeGlobalStyle(nodes, styles) {
        root._applyingGlobalStyle = true
        for (var i = 0; i < nodes.length; i++)
            nodes[i].style = styles[i]
        root._applyingGlobalStyle = false
    }

    function _applyGlobalStyle(index: int) {
        if (index === root._globalStyleModel.length - 1)
            return
        root._pendingGlobalStyleIndex = index
        var style = root._globalStyleModel[index].value
        var nodes = root._styledNodes()
        var prevStyles = []
        var nextStyles = []
        for (var i = 0; i < nodes.length; i++) {
            prevStyles.push(nodes[i].style)
            nextStyles.push(style)
        }
        if (MatusEditMode.active) {
            MatusEditMode.historyPush({
                undo: () => root._writeGlobalStyle(nodes, prevStyles),
                redo: () => root._writeGlobalStyle(nodes, nextStyles)
            })
        }
        root._writeGlobalStyle(nodes, nextStyles)
        MatusLogger.log("Set", "Global widget style: " + style)
    }

    function _applyBorderColorRole(role: string) {
        var prevRole = root._activeBorderColorRole
        if (prevRole === role)
            return
        if (MatusEditMode.active) {
            MatusEditMode.historyPush({
                undo: () => MatusConfig.commitPathValue("backgroundWidgets.borderColorRole", prevRole),
                redo: () => MatusConfig.commitPathValue("backgroundWidgets.borderColorRole", role)
            })
        }
        MatusConfig.commitPathValue("backgroundWidgets.borderColorRole", role)
        MatusLogger.log("Set", "Global widget border color role: " + role)
    }

    function _applyBorderOpacity(opacity: real) {
        var nextOpacity = Math.round(opacity * 100) / 100
        var prevOpacity = MatusConfig.backgroundWidgets.borderOpacity
        if (Math.abs(prevOpacity - nextOpacity) < 0.001)
            return
        if (MatusEditMode.active) {
            MatusEditMode.historyPush({
                undo: () => MatusConfig.commitPathValue("backgroundWidgets.borderOpacity", prevOpacity),
                redo: () => MatusConfig.commitPathValue("backgroundWidgets.borderOpacity", nextOpacity)
            })
        }
        MatusConfig.commitPathValue("backgroundWidgets.borderOpacity", nextOpacity)
        MatusLogger.log("Set", "Global widget border opacity: " + nextOpacity)
    }

    spacing: Math.round(2 * Theming.spacingMultiplier)

    // Global widget style preset
    MatusConnectedRow {
        Layout.fillWidth: true
        first: true
        tone: root.tone
        interactive: false
        active: true
        iconName: "style"
        title: "Widget style"
        subtitle: "One preset for every widget. Per-widget overrides show as Custom."

        rightChildren: [
            MatusSplitButton {
                model: root._globalStyleModel
                currentIndex: root._globalStyleIndex()
                onSelected: index => root._applyGlobalStyle(index)
            }
        ]
    }

    // Global widget shadow toggle
    MatusToggleRow {
        Layout.fillWidth: true
        tone: root.tone
        configKey: "backgroundWidgets.showShadows"
        iconName: "shadow"
        title: "Enable shadows"
        subtitle: "Cast a soft drop shadow behind widget cards and shapes"
        active: MatusConfig.backgroundWidgets.showShadows
        checked: MatusConfig.backgroundWidgets.showShadows
    }

    // Global widget border toggle
    MatusToggleRow {
        Layout.fillWidth: true
        last: !root._bordersEnabled
        tone: root.tone
        configKey: "backgroundWidgets.showBorders"
        iconName: "border_outer"
        title: "Enable borders"
        subtitle: "Outline widget frames and cards globally across all presets"
        active: root._bordersEnabled
        checked: root._bordersEnabled
    }

    // Outer frame border thickness
    MatusStepperRow {
        Layout.fillWidth: true
        visible: root._bordersEnabled
        tone: root.tone
        configKey: "backgroundWidgets.borderWidth"
        iconName: "line_weight"
        title: "Border thickness"
        subtitle: "Outer widget frame width (inner cards stay 1 px)"
        from: 1
        to: 4
        stepSize: 1
        suffix: " px"
        defaultValue: 2
        value: Math.max(1, Math.min(4, Math.round(MatusConfig.backgroundWidgets.borderWidth)))
    }

    // Border opacity
    MatusStepperRow {
        Layout.fillWidth: true
        visible: root._bordersEnabled
        last: true
        tone: root.tone
        iconName: "opacity"
        title: "Border opacity"
        subtitle: "Transparency of the widget border outline"
        from: 0
        to: 100
        stepSize: 10
        suffix: "%"
        defaultValue: 30
        value: Math.round(MatusConfig.backgroundWidgets.borderOpacity * 100)
        onValueModified: function (newValue) {
            root._applyBorderOpacity(Math.round(newValue) / 100)
        }
        onResetClicked: root._applyBorderOpacity(0.3)
    }

    // Border colour swatch grid matching shell surface borders
    HubIllustratorCard {
        id: borderColorCard

        Layout.fillWidth: true
        Layout.topMargin: Math.round(6 * Theming.spacingMultiplier)
        visible: root._bordersEnabled
        tone: root.tone
        icon: "palette"
        title: "Border colour"
        subtitle: root._borderColorRoles.find(role => role.role === root._activeBorderColorRole)?.label ?? "Primary"

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Math.round(10 * Theming.spacingMultiplier)
            rowSpacing: Math.round(10 * Theming.spacingMultiplier)

            Repeater {
                model: root._borderColorRoles

                delegate: GridTile {
                    id: borderSwatchTile

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(84 * Theming.paddingMultiplier)
                    tone: borderColorCard.effTone
                    active: root._activeBorderColorRole === modelData.role
                    onClicked: {
                        MatusSoundService.playUi("ui-click")
                        root._applyBorderColorRole(modelData.role)
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusColorSwatch {
                            anchors.horizontalCenter: parent.horizontalCenter
                            colors: [Theming.resolveShellBorderColor(borderSwatchTile.modelData.role)]
                        }

                        MatusText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: borderSwatchTile.modelData.label
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Medium
                            color: borderSwatchTile.active ? borderColorCard.effTone.accOn : borderColorCard.effTone.on

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

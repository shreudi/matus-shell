pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual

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
    readonly property string _activeBorderColorRole: MatusConfig.backgroundWidgets.borderColorRole || "adaptive"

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
        var prevRole = MatusConfig.backgroundWidgets.borderColorRole || "adaptive"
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

    function _checkColorForRole(role: string): color {
        if (role === "primary")
            return Theming.primaryOn
        if (role === "secondary")
            return Theming.secondaryOn
        if (role === "tertiary")
            return Theming.tertiaryOn
        return Theming.surface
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
    MatusSliderRow {
        Layout.fillWidth: true
        visible: root._bordersEnabled
        tone: root.tone
        configKey: "backgroundWidgets.borderWidth"
        iconName: "line_weight"
        title: "Border thickness"
        subtitle: "Outer widget frame width (inner cards stay 1 px)"
        minValue: 1
        maxValue: 4
        stepSize: 1
        unit: " px"
        defaultValue: 1
        value: Math.max(1, Math.min(4, Math.round(MatusConfig.backgroundWidgets.borderWidth)))
    }

    // Border color role picker: adaptive Auto pill + M3 swatch circles
    MatusConnectedRow {
        Layout.fillWidth: true
        visible: root._bordersEnabled
        last: true
        tone: root.tone
        interactive: false
        active: true
        iconName: "palette"
        title: "Border color"
        subtitle: "Auto matches each style preset, or pick an explicit theme role"

        rightChildren: [
            Row {
                spacing: Math.round(6 * Theming.spacingMultiplier)

                MatusChip {
                    anchors.verticalCenter: parent.verticalCenter
                    tone: root.tone
                    size: MatusChip.Size.S
                    text: "Auto"
                    active: root._activeBorderColorRole === "adaptive"
                    onClicked: root._applyBorderColorRole("adaptive")
                }

                Repeater {
                    model: root._borderColorRoles

                    delegate: Item {
                        id: swatchItem

                        required property var modelData

                        readonly property bool _selected: root._activeBorderColorRole === swatchItem.modelData.role
                        readonly property color _swatchColor: Theming.roleColor(swatchItem.modelData.role)
                        readonly property color _checkColor: root._checkColorForRole(swatchItem.modelData.role)

                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(28 * Theming.paddingMultiplier)
                        height: width
                        scale: swatchMa.containsPress ? 0.92 : (swatchMa.containsMouse ? 1.08 : 1.0)

                        Behavior on scale {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        // Outer selection halo
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: swatchItem._selected ? Math.max(2, Math.round(2 * Theming.paddingMultiplier)) : 0
                            border.color: Theming.withAlpha(Theming.surfaceOn, 0.72)
                        }

                        // Theme color swatch circle
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(22 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            color: swatchItem._swatchColor

                            MatusIcon {
                                anchors.centerIn: parent
                                visible: swatchItem._selected
                                text: "check"
                                font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                                color: swatchItem._checkColor
                            }
                        }

                        MouseArea {
                            id: swatchMa

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                MatusSoundService.playUi("ui-click")
                                root._applyBorderColorRole(swatchItem.modelData.role)
                            }
                        }
                    }
                }
            }
        ]
    }
}

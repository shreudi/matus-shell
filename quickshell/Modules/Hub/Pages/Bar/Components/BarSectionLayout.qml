pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Pages.Bar.Components

MatusConnectedRect {
    id: root

    property string sectionTitle: ""
    property var layout: []
    property var availableWidgets: []
    property var registry: BarWidgetRegistry
    property var onUpdate: function (list) {}
    property int maxWidgets: 0
    property string itemLabel: "widget"
    property string itemLabelPlural: "widgets"
    property string headerIcon: "widgets"
    property bool showReorderButtons: false
    property bool allowCenterPin: false
    property string centeredWidget: ""
    property var onCenterPinChanged: function (id) {}
    property string expandedSection: ""
    property HubState hubState: null
    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    property bool isRemoving: false
    readonly property bool dropdownOpen: root.expandedSection === root.sectionTitle
    readonly property int widgetCount: root.layout ? root.layout.length : 0
    readonly property bool _atLimit: root.maxWidgets > 0 && root.widgetCount >= root.maxWidgets
    readonly property int padX: Math.round(14 * Theming.paddingMultiplier)
    readonly property int padY: Math.round(14 * Theming.paddingMultiplier)
    readonly property int sectionGap: Math.round(10 * Theming.spacingMultiplier)
    readonly property real pickerTrailingSlack: 1 + root.sectionGap * (1 - pickerHost.height / Math.max(1, pickerHost.effectiveDetailHeight))

    // Drag-to-reorder state (mirrors Dashboard TodoList rows)
    property string _draggingUid: ""
    property int _dragFromIdx: -1
    property int _dragTargetIdx: -1
    readonly property bool _dragActive: root._draggingUid !== ""

    signal toggleRequest

    function moveTo(idx, target) {
        if (idx === target || idx < 0 || target < 0 || idx >= root.widgetCount || target >= root.widgetCount)
            return
        let list = root.layout ? root.layout.slice() : []
        const moved = list.splice(idx, 1)[0]
        list.splice(target, 0, moved)
        root.onUpdate(list)
        MatusLogger.log("Bar", "Reordered " + root.sectionTitle + ": " + idx + " → " + target)
    }

    function removeWidget(idx) {
        if (idx < 0 || idx >= root.widgetCount) {
            root.isRemoving = false
            return
        }
        let list = root.layout.slice()
        const removed = list.splice(idx, 1)[0]
        root.onUpdate(list)
        if (root.allowCenterPin && removed === root.centeredWidget && list.indexOf(removed) === -1)
            root.onCenterPinChanged("")
        root.isRemoving = false
    }

    Layout.fillWidth: true
    Layout.preferredHeight: mainCol.implicitHeight + padY * 2 - root.pickerTrailingSlack

    Column {
        id: mainCol

        x: root.padX
        y: root.padY
        width: root.width - root.padX * 2
        spacing: root.sectionGap

        // Section header row inside the connected card
        RowLayout {
            width: parent.width
            height: Math.round(36 * Theming.paddingMultiplier)
            spacing: Theming.spacingMd

            MaterialShapeIcon {
                iconName: root.headerIcon
                iconSize: Theming.iconSizeSm
                padding: Math.round(3 * Theming.paddingMultiplier)
                containerColor: root.effTone.acc
                iconColor: root.effTone.accOn
                Layout.preferredWidth: Math.round(32 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(32 * Theming.paddingMultiplier)
                Layout.alignment: Qt.AlignVCenter
            }

            RowLayout {
                spacing: Theming.spacingSm
                Layout.alignment: Qt.AlignVCenter

                MatusText {
                    text: root.sectionTitle
                    color: root.effTone.acc
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }

                MatusText {
                    text: "•"
                    size: Theming.fontSizeSmall
                    color: Theming.surfaceOn
                    weight: MatusText.Weight.Medium
                    Layout.alignment: Qt.AlignVCenter
                }

                MatusText {
                    text: (root.maxWidgets > 0 ? root.widgetCount + " / " + root.maxWidgets + " " : root.widgetCount + " ") + (root.widgetCount === 1 ? root.itemLabel : root.itemLabelPlural)
                    size: Theming.fontSizeSmall
                    color: root.effTone.acc
                    weight: MatusText.Weight.Medium
                }
            }

            Item {
                Layout.fillWidth: true
            }

            MatusIconButton {
                enabled: root.dropdownOpen || !root._atLimit
                iconName: root.dropdownOpen ? "close" : "add"
                buttonSize: Math.round(32 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeSm
                bgColor: root.dropdownOpen ? root.effTone.acc : root.effTone.bg
                iconColor: root.dropdownOpen ? root.effTone.accOn : root.effTone.on
                hoverColor: root.effTone.acc
                hoverIconColor: root.effTone.accOn
                Layout.alignment: Qt.AlignVCenter
                onClicked: root.toggleRequest()
            }
        }

        // Empty state when section has no widgets
        Rectangle {
            visible: root.widgetCount === 0
            width: parent.width
            height: Theming.rowHeight
            radius: Theming.radiusSm
            color: Theming.withAlpha(Theming.surfaceContainerHigh, 0.2)

            RowLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusIcon {
                    text: root.headerIcon
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    font.pixelSize: Theming.iconSizeSm
                }

                MatusText {
                    text: "No " + root.itemLabelPlural + " in this section. Click '+' above."
                    size: Theming.fontSizeSmall
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityDisabled)
                }
            }
        }

        // Placed widgets list
        Column {
            id: rowsCol

            visible: root.widgetCount > 0
            width: parent.width
            spacing: Math.round(4 * Theming.spacingMultiplier)

            move: Transition {
                DragShiftAnim {}
            }

            Repeater {
                id: widgetRepeater

                model: ScriptModel {
                    objectProp: "uid"
                    values: {
                        const ids = root.layout ?? []
                        const seen = {}
                        // Occurrence-ordinal uids stay stable under reorder so the
                        // ScriptModel diff sees moves, not recreate-all (repeatable widgets)
                        return ids.map(id => {
                            seen[id] = (seen[id] ?? 0) + 1
                            return {
                                id: id,
                                uid: id + "#" + (seen[id] - 1)
                            }
                        })
                    }
                }

                delegate: MatusConnectedRect {
                    id: rowCard

                    required property var modelData
                    required property int index

                    readonly property string uid: rowCard.modelData.uid
                    readonly property string glanceId: rowCard.modelData.id
                    readonly property var widgetInfo: root.registry.getWidget(rowCard.glanceId)
                    readonly property string icon: rowCard.widgetInfo.icon
                    readonly property string name: rowCard.widgetInfo.name
                    readonly property bool hasStyleOptions: rowCard.widgetInfo.styleOptions && rowCard.widgetInfo.styleOptions.length > 0
                    readonly property bool hasSubPage: (rowCard.widgetInfo.settingsRoute ?? "") !== ""
                    readonly property real rowStep: rowCard.height + rowsCol.spacing

                    // Drag-to-reorder state (mirrors Dashboard TodoList rows)
                    readonly property bool isDragging: root._draggingUid === rowCard.uid
                    property real visualOffset: {
                        if (!root._dragActive || rowCard.isDragging)
                            return 0
                        const from = root._dragFromIdx
                        const target = root._dragTargetIdx
                        if (from === -1 || target === -1 || from === target)
                            return 0
                        if (from < target) {
                            if (rowCard.index > from && rowCard.index <= target)
                                return -rowCard.rowStep
                        } else if (from > target) {
                            if (rowCard.index >= target && rowCard.index < from)
                                return rowCard.rowStep
                        }
                        return 0
                    }

                    property real dragY: 0
                    property real grabOffsetY: 0
                    property int exitingIndex: -1

                    function remove() {
                        if (root.isRemoving || exitAnim.running)
                            return
                        root.isRemoving = true
                        exitingIndex = rowCard.index
                        exitAnim.start()
                    }

                    function updateDragFromSceneY(sceneY) {
                        const cursorY = rowsCol.mapFromItem(null, 0, sceneY).y
                        const desiredTop = cursorY - rowCard.grabOffsetY
                        rowCard.dragY = desiredTop - rowCard.y
                        const rawTarget = Math.floor((desiredTop + rowCard.rowStep * 0.5) / rowCard.rowStep)
                        root._dragTargetIdx = Math.max(0, Math.min(root.widgetCount - 1, rawTarget))
                    }

                    onModelDataChanged: {
                        rowCard.x = 0
                        rowCard.opacity = 1
                    }

                    width: parent ? parent.width : 0
                    height: Theming.rowHeight
                    z: rowCard.isDragging ? 100 : 1
                    // Dragged row morphs to a full pill (outer corners) while floating
                    first: rowCard.index === 0 || rowCard.isDragging
                    last: rowCard.index === root.widgetCount - 1 || rowCard.isDragging
                    color: rowCard.isDragging ? root.effTone.pill : (rowMa.containsMouse ? Theming.withAlpha(Theming.mix(root.effTone.on, root.effTone.well, Theming.opacityHover), MatusConfig.appearance.layerTransparency) : root.effTone.well)

                    transform: Translate {
                        y: rowCard.isDragging ? rowCard.dragY : rowCard.visualOffset
                    }

                    Behavior on visualOffset {
                        DragShiftAnim {}
                    }

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    MouseArea {
                        id: rowMa

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theming.spacingSm
                        anchors.rightMargin: Theming.spacingMd
                        spacing: Theming.spacingSm

                        // Drag grip handle
                        Item {
                            Layout.preferredWidth: Math.round(28 * Theming.paddingMultiplier)
                            Layout.preferredHeight: Math.round(28 * Theming.paddingMultiplier)
                            Layout.alignment: Qt.AlignVCenter

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: gripMa.pressed || rowCard.isDragging ? Theming.withAlpha(root.effTone.acc, Theming.opacityPress) : (gripMa.containsMouse ? Theming.withAlpha(root.effTone.on, Theming.opacityHover) : "transparent")

                                MatusIcon {
                                    anchors.centerIn: parent
                                    text: "drag_indicator"
                                    color: gripMa.pressed || rowCard.isDragging ? root.effTone.acc : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                                    font.pixelSize: Theming.iconSizeSm
                                }
                            }

                            MouseArea {
                                id: gripMa

                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !root.isRemoving
                                preventStealing: true
                                cursorShape: gripMa.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                onPressed: mouse => {
                                    mouse.accepted = true
                                    root._draggingUid = rowCard.uid
                                    root._dragFromIdx = rowCard.index
                                    root._dragTargetIdx = rowCard.index
                                    rowCard.grabOffsetY = gripMa.mapToItem(rowCard, 0, mouse.y).y
                                    rowCard.dragY = 0
                                    rowCard.updateDragFromSceneY(gripMa.mapToItem(null, 0, mouse.y).y)
                                }

                                onPositionChanged: mouse => {
                                    if (!rowCard.isDragging)
                                        return
                                    rowCard.updateDragFromSceneY(gripMa.mapToItem(null, 0, mouse.y).y)
                                }

                                onReleased: {
                                    if (!rowCard.isDragging)
                                        return
                                    const offset = root._dragTargetIdx - root._dragFromIdx
                                    root._draggingUid = ""
                                    root._dragFromIdx = -1
                                    root._dragTargetIdx = -1
                                    rowCard.dragY = 0
                                    if (offset !== 0)
                                        root.moveTo(rowCard.index, rowCard.index + offset)
                                }

                                onCanceled: {
                                    root._draggingUid = ""
                                    root._dragFromIdx = -1
                                    root._dragTargetIdx = -1
                                    rowCard.dragY = 0
                                }
                            }
                        }

                        // Widget identity chip
                        MatusChip {
                            iconName: rowCard.icon
                            text: rowCard.name
                            size: MatusChip.Size.S
                            active: true
                            clickable: false
                            tone: root.effTone
                            Layout.alignment: Qt.AlignVCenter
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Inline style selector (split button)
                        Loader {
                            active: rowCard.hasStyleOptions
                            visible: active
                            Layout.alignment: Qt.AlignVCenter

                            sourceComponent: MatusSplitButton {
                                mode: MatusSplitButton.Mode.TextOnly
                                type: MatusSplitButton.Type.Tonal
                                model: root.registry.getStyleOptions(rowCard.glanceId)
                                currentIndex: root.registry.getStyleIndex(rowCard.glanceId)
                                buttonHeight: Math.round(28 * Theming.paddingMultiplier)
                                fontSize: Theming.fontSizeSmall
                                onSelected: function (idx) {
                                    root.registry.setStyleByIndex(rowCard.glanceId, idx)
                                }
                            }
                        }

                        // Pin-to-center toggle (middle section & island idle row)
                        MatusIconButton {
                            readonly property bool _isPinned: root.allowCenterPin && root.centeredWidget === rowCard.glanceId && rowCard.uid === rowCard.glanceId + "#0"

                            visible: root.allowCenterPin && rowCard.uid === rowCard.glanceId + "#0"
                            iconName: "align_horizontal_center"
                            buttonSize: Math.round(28 * Theming.paddingMultiplier)
                            iconSize: Theming.iconSize
                            bgColor: _isPinned ? root.effTone.acc : root.effTone.bg
                            iconColor: _isPinned ? root.effTone.accOn : root.effTone.on
                            hoverColor: _isPinned ? root.effTone.acc : Theming.mix(root.effTone.on, root.effTone.bg, Theming.opacityHover)
                            hoverIconColor: _isPinned ? root.effTone.accOn : root.effTone.on
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: root.onCenterPinChanged(_isPinned ? "" : rowCard.glanceId)
                        }

                        // Widget detailed settings button
                        MatusIconButton {
                            visible: rowCard.hasSubPage
                            iconName: "settings"
                            buttonSize: Math.round(28 * Theming.paddingMultiplier)
                            iconSize: Theming.iconSize
                            bgColor: root.effTone.bg
                            iconColor: root.effTone.on
                            hoverColor: Theming.mix(root.effTone.on, root.effTone.bg, Theming.opacityHover)
                            hoverIconColor: root.effTone.on
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: {
                                if (root.hubState && (rowCard.widgetInfo.settingsRoute ?? "") !== "")
                                    root.hubState.openSubPage(rowCard.widgetInfo.settingsRoute)
                            }
                        }

                        // Reorder buttons (up/down)
                        MatusIconButton {
                            visible: root.showReorderButtons
                            enabled: !root.isRemoving && rowCard.index > 0
                            iconName: "arrow_upward"
                            buttonSize: Math.round(28 * Theming.paddingMultiplier)
                            iconSize: Theming.iconSize
                            bgColor: root.effTone.bg
                            iconColor: root.effTone.on
                            hoverColor: Theming.mix(root.effTone.on, root.effTone.bg, Theming.opacityHover)
                            hoverIconColor: root.effTone.on
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: root.moveTo(rowCard.index, rowCard.index - 1)
                        }

                        MatusIconButton {
                            visible: root.showReorderButtons
                            enabled: !root.isRemoving && rowCard.index < root.widgetCount - 1
                            iconName: "arrow_downward"
                            buttonSize: Math.round(28 * Theming.paddingMultiplier)
                            iconSize: Theming.iconSize
                            bgColor: root.effTone.bg
                            iconColor: root.effTone.on
                            hoverColor: Theming.mix(root.effTone.on, root.effTone.bg, Theming.opacityHover)
                            hoverIconColor: root.effTone.on
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: root.moveTo(rowCard.index, rowCard.index + 1)
                        }

                        // Remove widget button
                        MatusIconButton {
                            enabled: !root.isRemoving
                            iconName: "delete"
                            buttonSize: Math.round(28 * Theming.paddingMultiplier)
                            iconSize: Theming.iconSize
                            bgColor: root.effTone.bg
                            iconColor: root.effTone.on
                            hoverColor: Theming.errorContainer
                            hoverIconColor: Theming.errorContainerOn
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: rowCard.remove()
                        }
                    }

                    // Delayed removal fires after the slide-out so the model drop is seamless
                    ParallelAnimation {
                        id: exitAnim

                        onStopped: {
                            const idx = rowCard.exitingIndex
                            rowCard.x = 0
                            rowCard.opacity = 1
                            root.removeWidget(idx)
                        }

                        NumberAnimation {
                            target: rowCard
                            property: "x"
                            to: -(rowCard.width ?? 0) * 0.5
                            duration: MatusMotion.durationMedium1
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandardAccel
                        }

                        NumberAnimation {
                            target: rowCard
                            property: "opacity"
                            to: 0
                            duration: MatusMotion.durationMedium1
                        }
                    }
                }
            }
        }

        // +1px floor keeps the slot alive while collapsing (see components.md §5.4)
        Item {
            width: parent.width
            height: pickerCol.implicitHeight + 1

            Column {
                id: pickerCol

                width: parent.width
                spacing: 0

                MatusDetailHost {
                    id: pickerHost

                    width: parent.width
                    expanded: root.dropdownOpen
                    detailHeight: -1
                    source: Qt.resolvedUrl("AvailableWidgetFlow.qml")
                }
            }
        }

        Binding {
            target: pickerHost.item
            property: "availableWidgets"
            value: root.availableWidgets
        }

        Connections {
            function onWidgetPicked(id) {
                let list = root.layout ? root.layout.slice() : []
                if (root.maxWidgets > 0 && list.length >= root.maxWidgets)
                    return
                if (!root.registry.getWidget(id).repeatable && list.indexOf(id) >= 0)
                    return
                list.push(id)
                root.onUpdate(list)
                if (root.maxWidgets > 0 && list.length >= root.maxWidgets && root.dropdownOpen)
                    root.toggleRequest()
            }

            ignoreUnknownSignals: true
            target: pickerHost.item
        }
    }

    // Shared FastSpatial anim so drag-room offsets cancel the model move on release
    component DragShiftAnim: MatusAnim {
        type: MatusAnim.FastSpatial
        duration: root._dragActive ? 0 : MatusMotion.durationFastSpatial
    }
}

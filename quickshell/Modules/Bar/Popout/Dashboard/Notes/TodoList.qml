pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import M3Shapes as M3
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Inputs
import qs.Components.Shapes
import qs.Components.Visual

Rectangle {
    id: root

    property bool isOpen: false
    property bool showTrash: false
    property bool isAdding: false
    property bool confirmEmptyTrash: false

    // Active drag-to-reorder state (shared across delegates, mirrors bg TodoWidget)
    property string draggingTaskId: ""
    property int draggingFromIndex: -1
    property int draggingTargetIndex: -1
    property bool isReorderingByDrag: false

    // Shape pool for checked morphing checkboxes
    readonly property list<int> morphShapeList: [M3.MaterialShape.Shape.Cookie4Sided, M3.MaterialShape.Shape.Cookie6Sided, M3.MaterialShape.Shape.Cookie9Sided, M3.MaterialShape.Shape.Cookie12Sided, M3.MaterialShape.Shape.Clover4Leaf, M3.MaterialShape.Shape.Sunny, M3.MaterialShape.Shape.VerySunny, M3.MaterialShape.Shape.SoftBurst, M3.MaterialShape.Shape.Ghostish, M3.MaterialShape.Shape.Gem, M3.MaterialShape.Shape.Pentagon, M3.MaterialShape.Shape.Diamond, M3.MaterialShape.Shape.Oval, M3.MaterialShape.Shape.Pill, M3.MaterialShape.Shape.Slanted]
    readonly property var filteredTasks: MatusTodoService.tasks
    readonly property int doneCount: filteredTasks.filter(t => t.done).length
    readonly property int pendingCount: filteredTasks.length - doneCount
    readonly property var deletedTasks: MatusTodoService.trash || []

    function getTaskShape(task) {
        if (!task)
            return morphShapeList[0]
        const idx = task.shapeIndex !== undefined ? Math.abs(task.shapeIndex) : 0
        return morphShapeList[idx % morphShapeList.length]
    }

    function moveTaskInView(taskId, offset) {
        const view = root.filteredTasks
        const viewIdx = view.findIndex(t => t.id === taskId)
        if (viewIdx === -1)
            return false
        const targetViewIdx = viewIdx + offset
        if (targetViewIdx < 0 || targetViewIdx >= view.length)
            return false
        const targetTaskId = view[targetViewIdx].id
        const all = MatusTodoService.tasks.slice()
        const fromIdx = all.findIndex(t => t.id === taskId)
        if (fromIdx === -1)
            return false
        const [removed] = all.splice(fromIdx, 1)
        const newTargetIdx = all.findIndex(t => t.id === targetTaskId)
        if (newTargetIdx === -1)
            return false
        all.splice(offset > 0 ? newTargetIdx + 1 : newTargetIdx, 0, removed)
        MatusTodoService.tasks = all
        MatusTodoService.save()
        return true
    }

    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    Timer {
        id: confirmEmptyTrashTimer

        interval: 3000
        onTriggered: root.confirmEmptyTrash = false
    }

    ColumnLayout {
        id: todoContent

        anchors.fill: parent
        anchors.margins: Theming.spacingMd
        spacing: Theming.spacingMd

        transform: Translate {
            id: contentSlide
        }

        RevealAnim {
            target: todoContent
            trigger: root.isOpen
            slide: contentSlide
            offset: Math.round(32 * Theming.paddingMultiplier)
            delayBase: 140
        }

        // Checklist header: icon + title + count pill + actions
        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacing

            Rectangle {
                Layout.preferredWidth: Theming.iconCircleSize
                Layout.preferredHeight: Theming.iconCircleSize
                radius: Theming.iconCircleSize / 2
                color: Theming.primaryContainer

                MatusIcon {
                    anchors.centerIn: parent
                    text: root.showTrash ? "delete_outline" : "checklist"
                    color: Theming.primaryContainerOn
                    font.pixelSize: Theming.iconSizeMd
                }
            }

            MatusText {
                text: root.showTrash ? "Trash" : "To-do"
                size: Theming.fontSizeLarge
                weight: MatusText.Weight.Medium
            }

            // Count badge pill
            Rectangle {
                implicitWidth: countText.implicitWidth + Theming.spacingMd
                implicitHeight: Math.round(20 * Theming.paddingMultiplier)
                radius: Theming.radiusPill
                color: Theming.withAlpha(Theming.surfaceOn, 0.08)

                MatusText {
                    id: countText

                    anchors.centerIn: parent
                    text: root.showTrash ? MatusTodoService.trashCount : (root.pendingCount === 0 ? "All done" : root.pendingCount + " left")
                    color: (!root.showTrash && root.pendingCount === 0) ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    size: Theming.fontSizeSmallest
                    weight: MatusText.Weight.Medium
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Empty Trash button (in trash view only)
            TintedIconButton {
                visible: root.showTrash && MatusTodoService.trashCount > 0
                iconName: root.confirmEmptyTrash ? "check" : "delete_sweep"
                active: root.confirmEmptyTrash
                bgColor: Theming.error
                iconColor: Theming.errorOn
                hoverColor: Theming.error
                hoverIconColor: Theming.errorOn
                onClicked: {
                    if (!root.confirmEmptyTrash) {
                        root.confirmEmptyTrash = true
                        confirmEmptyTrashTimer.restart()
                    } else {
                        confirmEmptyTrashTimer.stop()
                        root.confirmEmptyTrash = false
                        MatusTodoService.emptyAllTrash()
                    }
                }
            }

            // Add Task button: spawns/destroys the bottom add input
            TintedIconButton {
                visible: !root.showTrash
                iconName: root.isAdding ? "close" : "add"
                active: root.isAdding
                onClicked: root.isAdding = !root.isAdding
            }

            // Clear Completed button (active view, only when there are done tasks)
            TintedIconButton {
                visible: !root.showTrash && root.doneCount > 0
                bgColor: Theming.tertiaryContainer
                iconColor: Theming.tertiaryContainerOn
                hoverColor: Theming.tertiary
                hoverIconColor: Theming.tertiaryOn
                iconName: "delete_sweep"
                onClicked: MatusTodoService.clearDone()
            }

            // Trashcan Toggle button
            TintedIconButton {
                iconName: root.showTrash ? "checklist" : "delete_outline"
                active: root.showTrash
                onClicked: {
                    root.confirmEmptyTrash = false
                    confirmEmptyTrashTimer.stop()
                    root.showTrash = !root.showTrash
                    if (root.showTrash)
                        root.isAdding = false
                }
            }
        }

        // List body: Active checklist or Categorized Trash
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Active to-do view
            ViewStage {
                anchors.fill: parent
                active: !root.showTrash && root.filteredTasks.length > 0

                ListView {
                    id: activeList

                    anchors.fill: parent
                    clip: true
                    layer.enabled: root.isOpen && visible && contentHeight > height
                    layer.effect: MatusFadeEffect {
                        view: activeList
                    }
                    spacing: Theming.spacingSm
                    model: ScriptModel {
                        objectProp: "id"
                        values: root.filteredTasks
                    }

                    delegate: TaskRow {
                        required property int index
                        required property var modelData

                        width: activeList.width
                        task: modelData
                        onToggled: id => MatusTodoService.toggleTask(id)
                        onRemoveRequested: id => MatusTodoService.removeTask(id)
                        onMoveRequested: (id, offset) => root.moveTaskInView(id, offset)
                    }

                    displaced: Transition {
                        NumberAnimation {
                            property: "y"
                            duration: root.isReorderingByDrag ? 0 : MatusMotion.durationFastSpatial
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveFastSpatial
                        }
                    }

                    // z -1 keeps it under the delegates so it only clears focus on empty space
                    MouseArea {
                        z: -1
                        anchors.fill: parent
                        onClicked: activeList.forceActiveFocus()
                    }

                    ScrollBar.vertical: MatusScrollBar {
                        flickable: activeList
                    }

                    MatusTrackpadWheel {
                        flickable: activeList
                    }
                }
            }

            // Active to-do empty state
            ViewStage {
                anchors.fill: parent
                active: !root.showTrash && root.filteredTasks.length === 0

                Column {
                    anchors.centerIn: parent
                    spacing: Theming.spacingMd

                    MatusIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "check_circle"
                        color: Theming.primary
                        font.pixelSize: Theming.iconSizeXXl
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "All clear for today"
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.Medium
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Add a task above to get started"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeSmall
                    }
                }
            }

            // Trash view (deleted tasks)
            ViewStage {
                anchors.fill: parent
                active: root.showTrash && root.deletedTasks.length > 0

                ListView {
                    id: trashList

                    anchors.fill: parent
                    clip: true
                    layer.enabled: root.isOpen && visible && trashList.visibleArea.heightRatio < 0.999
                    layer.effect: MatusFadeEffect {
                        view: trashList
                    }
                    spacing: Theming.spacingSm
                    model: ScriptModel {
                        objectProp: "id"
                        values: root.deletedTasks
                    }

                    delegate: TrashTaskRow {
                        required property var modelData

                        width: trashList.width
                        task: modelData
                        onRestoreRequested: id => MatusTodoService.restoreTask(id)
                        onDeleteRequested: id => MatusTodoService.permanentlyDeleteTask(id)
                    }

                    MatusTrackpadWheel {
                        flickable: trashList
                    }

                    ScrollBar.vertical: MatusScrollBar {
                        flickable: trashList
                    }
                }
            }

            // Trash empty state
            ViewStage {
                anchors.fill: parent
                active: root.showTrash && root.deletedTasks.length === 0

                Column {
                    anchors.centerIn: parent
                    spacing: Theming.spacingMd

                    MatusIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "auto_delete"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeXXl
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Trash is empty"
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.Medium
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Deleted tasks will appear here"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeSmall
                    }
                }
            }
        }

        // Add-task input: spawned by the header add button, destroyed on exit
        Loader {
            id: addInputLoader

            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.implicitHeight : 0
            active: root.isAdding && !root.showTrash

            sourceComponent: RowLayout {
                id: addTaskRow

                width: parent.width
                spacing: Theming.spacing

                Component.onCompleted: {
                    addRowFade.reset()
                    addRowFade.start()
                    taskInput.forceActiveFocus()
                }

                StyledTextInput {
                    id: taskInput

                    Layout.fillWidth: true
                    placeholderText: "Add a task…"
                    onAccepted: {
                        const trimmed = text.trim()
                        if (trimmed === "")
                            return
                        MatusTodoService.addTask(trimmed)
                        taskInput.text = ""
                    }
                    Keys.onEscapePressed: root.isAdding = false
                }

                FadeAnim {
                    id: addRowFade

                    target: addTaskRow
                }
            }

            Behavior on Layout.preferredHeight {
                MatusAnim {
                    type: item ? MatusAnim.FastSpatial : MatusAnim.StandardSmall
                }
            }
        }
    }

    // Active task row
    component TaskRow: Rectangle {
        id: rowRoot

        property var task: null
        readonly property bool done: task !== null && task.done
        readonly property int taskShape: root.getTaskShape(task)

        // Drag-to-reorder state (mirrors bg TodoWidget task cards)
        readonly property bool isDragging: root.draggingTaskId === (task ? task.id : "")
        property real visualOffset: {
            if (root.draggingTaskId === "" || rowRoot.isDragging)
                return 0
            const from = root.draggingFromIndex
            const target = root.draggingTargetIndex
            if (from === -1 || target === -1 || from === target)
                return 0
            const step = rowRoot.height + Theming.spacingSm
            if (from < target) {
                if (rowRoot.index > from && rowRoot.index <= target)
                    return -step
            } else if (from > target) {
                if (rowRoot.index >= target && rowRoot.index < from)
                    return step
            }
            return 0
        }

        property real dragY: 0
        property real grabOffsetY: 0
        property real lastCursorSceneY: 0

        property bool actionCommitted: false
        property bool isDeleting: false
        property real scratchProgress: 0.0
        property real rowOpacity: 1.0
        property real collapseFactor: 1.0

        signal toggled(string id)
        signal removeRequested(string id)
        signal moveRequested(string id, int offset)

        function commitDeletion() {
            if (!actionCommitted && task && task.id) {
                actionCommitted = true
                scratchDeleteAnimation.stop()
                rowRoot.removeRequested(task.id)
            }
        }

        function updateDragFromSceneY(sceneY) {
            rowRoot.lastCursorSceneY = sceneY
            const list = rowRoot.ListView.view
            if (!list || !list.contentItem)
                return
            const cursorYInContent = list.contentItem.mapFromItem(null, 0, sceneY).y
            const desiredTop = cursorYInContent - rowRoot.grabOffsetY
            rowRoot.dragY = desiredTop - rowRoot.y

            const step = rowRoot.height + Theming.spacingSm
            const totalItems = root.filteredTasks.length
            const rawTarget = Math.floor((desiredTop + step * 0.5) / step)
            root.draggingTargetIndex = Math.max(0, Math.min(totalItems - 1, rawTarget))
        }

        Component.onDestruction: {
            if (isDeleting && !actionCommitted && task && task.id) {
                actionCommitted = true
                rowRoot.removeRequested(task.id)
            }
        }

        implicitHeight: Math.round(36 * Theming.paddingMultiplier) * collapseFactor
        radius: Math.round(10 * Theming.paddingMultiplier)
        clip: true
        opacity: rowOpacity
        z: isDragging ? 100 : 1
        color: isDragging ? Theming.withAlpha(Theming.primaryContainer, 0.90) : Theming.withAlpha(Theming.surfaceContainerHigh, done ? 0.25 : (rowHover.hovered ? MatusConfig.appearance.layerTransparency : 0.4))

        transform: Translate {
            y: rowRoot.isDragging ? rowRoot.dragY : rowRoot.visualOffset
        }

        Behavior on visualOffset {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        // Keep the dragged card glued to the cursor while the list scrolls
        Connections {
            function onContentYChanged() {
                if (rowRoot.isDragging)
                    rowRoot.updateDragFromSceneY(rowRoot.lastCursorSceneY)
            }

            target: rowRoot.isDragging ? rowRoot.ListView.view : null
        }

        HoverHandler {
            id: rowHover
        }

        // Click anywhere on the card toggles the task (same as bg TodoWidget)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!rowRoot.isDeleting && !rowRoot.actionCommitted)
                    rowRoot.toggled(rowRoot.task ? rowRoot.task.id : "")
            }
        }

        // 1-Second Scratching & Fade-out Animation for Deletion
        SequentialAnimation {
            id: scratchDeleteAnimation

            ScriptAction {
                script: rowRoot.isDeleting = true
            }

            ParallelAnimation {
                NumberAnimation {
                    target: rowRoot
                    property: "scratchProgress"
                    from: 0.0
                    to: 1.0
                    duration: MatusMotion.durationMedium2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandard
                }

                NumberAnimation {
                    target: taskLabel
                    property: "opacity"
                    to: 0.4
                    duration: MatusMotion.durationMedium2
                }
            }

            ParallelAnimation {
                NumberAnimation {
                    target: rowRoot
                    property: "rowOpacity"
                    to: 0.0
                    duration: MatusMotion.durationMedium1
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandardAccel
                }

                NumberAnimation {
                    target: rowRoot
                    property: "collapseFactor"
                    to: 0
                    duration: MatusMotion.durationLong1
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandard
                }
            }

            ScriptAction {
                script: rowRoot.commitDeletion()
            }
        }

        RowLayout {
            id: rowLayout

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Theming.spacing
            anchors.rightMargin: Theming.spacing
            spacing: Theming.spacingSm

            // Custom Checkbox with M3Shapes Morphing Animation
            MouseArea {
                id: checkMouseArea

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Math.round(22 * Theming.paddingMultiplier)
                implicitHeight: implicitWidth
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!rowRoot.isDeleting && !rowRoot.actionCommitted)
                        rowRoot.toggled(rowRoot.task ? rowRoot.task.id : "")
                }

                MaterialShape {
                    id: checkShape

                    readonly property bool isChecked: rowRoot.done

                    anchors.centerIn: parent
                    implicitSize: 18

                    shape: isChecked ? rowRoot.taskShape : M3.MaterialShape.Shape.Square
                    color: isChecked ? Theming.primary : "transparent"
                    strokeColor: isChecked ? Theming.primary : (checkMouseArea.containsMouse || rowHover.hovered ? Theming.primary : Theming.outline)
                    strokeWidth: isChecked ? 0 : 1.5
                    scale: checkMouseArea.pressed ? 0.88 : (checkMouseArea.containsMouse ? 1.08 : 1.0)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    Behavior on strokeColor {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    Behavior on scale {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "check"
                        color: Theming.primaryOn
                        font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                        visible: opacity > 0
                        opacity: checkShape.isChecked ? 1.0 : 0.0
                        scale: checkShape.isChecked ? 1.0 : 0.4

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        Behavior on scale {
                            MatusAnim {
                                type: MatusAnim.DefaultSpatial
                            }
                        }
                    }
                }
            }

            // Task text with marquee on hover and animated strikethrough drawing line
            Item {
                id: textContainer

                readonly property bool isOverflowing: textContainer.width > 0 && taskLabel.implicitWidth > textContainer.width
                readonly property bool isMarqueeActive: rowHover.hovered && isOverflowing && !rowRoot.isDeleting && !rowRoot.isDragging
                property real textFade: 1.0

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: Math.max(22, taskLabel.implicitHeight)
                clip: true

                Item {
                    id: textFadeWrapper

                    anchors.fill: parent
                    opacity: textContainer.textFade

                    MatusText {
                        id: taskLabel

                        anchors.verticalCenter: parent.verticalCenter
                        x: 0
                        width: textContainer.isMarqueeActive ? implicitWidth : parent.width
                        text: rowRoot.task ? rowRoot.task.text : ""
                        size: Theming.fontSizeSmall
                        weight: rowRoot.done ? MatusText.Weight.Regular : MatusText.Weight.Medium
                        color: rowRoot.done ? Theming.withAlpha(Theming.surfaceOn, 0.40) : Theming.surfaceOn
                        elide: textContainer.isMarqueeActive ? Text.ElideNone : Text.ElideRight
                        maximumLineCount: 1

                        onTextChanged: {
                            marqueeAnim.stop()
                            textContainer.textFade = 1.0
                            x = 0
                        }

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    Rectangle {
                        id: strikeLine

                        visible: rowRoot.isDeleting || rowRoot.done || width > 0
                        anchors.left: taskLabel.left
                        anchors.verticalCenter: taskLabel.verticalCenter
                        height: 1.5
                        radius: 1
                        color: rowRoot.isDeleting ? Theming.error : Theming.primary
                        width: rowRoot.isDeleting ? (Math.min(taskLabel.implicitWidth, taskLabel.width) * rowRoot.scratchProgress) : (rowRoot.done ? Math.min(taskLabel.implicitWidth, taskLabel.width) : 0)

                        Behavior on width {
                            // Filtered out while deleting so the scratch draw stays frame-exact
                            enabled: !rowRoot.isDeleting

                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }
                    }
                }

                SequentialAnimation {
                    id: marqueeAnim

                    running: textContainer.isMarqueeActive
                    loops: Animation.Infinite

                    PauseAnimation {
                        duration: 500
                    }

                    NumberAnimation {
                        target: taskLabel
                        property: "x"
                        from: 0
                        to: -(taskLabel.implicitWidth - textContainer.width + 12)
                        duration: Math.max(1200, (taskLabel.implicitWidth - textContainer.width + 12) * 25)
                        easing.type: Easing.Linear
                    }

                    PauseAnimation {
                        duration: 600
                    }

                    NumberAnimation {
                        target: textContainer
                        property: "textFade"
                        from: 1.0
                        to: 0.0
                        duration: MatusMotion.durationFastEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }

                    ScriptAction {
                        script: taskLabel.x = 0
                    }

                    NumberAnimation {
                        target: textContainer
                        property: "textFade"
                        from: 0.0
                        to: 1.0
                        duration: MatusMotion.durationFastEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }

                Connections {
                    function onHoveredChanged() {
                        if (!rowHover.hovered) {
                            marqueeAnim.stop()
                            textContainer.textFade = 1.0
                            taskLabel.x = 0
                        }
                    }

                    target: rowHover
                }
            }

            // Action cluster: Drag Grip + Delete
            RowLayout {
                spacing: 2
                opacity: rowHover.hovered ? 1.0 : 0.0
                enabled: rowHover.hovered

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Item {
                    Layout.preferredWidth: Math.round(22 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(22 * Theming.paddingMultiplier)

                    Rectangle {
                        anchors.fill: parent
                        radius: 999
                        color: gripMouse.pressed || rowRoot.isDragging ? Theming.withAlpha(Theming.primary, 0.20) : (gripMouse.containsMouse ? Theming.withAlpha(Theming.surfaceOn, 0.12) : "transparent")

                        MatusIcon {
                            anchors.centerIn: parent
                            text: "drag_indicator"
                            color: gripMouse.pressed || rowRoot.isDragging ? Theming.primary : (gripMouse.containsMouse ? Theming.surfaceOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary))
                            font.pixelSize: Theming.iconSizeSm
                        }
                    }

                    MouseArea {
                        id: gripMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        z: 2

                        onPressed: mouse => {
                            mouse.accepted = true
                            root.isReorderingByDrag = true
                            root.draggingTaskId = rowRoot.task ? rowRoot.task.id : ""
                            root.draggingFromIndex = rowRoot.index
                            root.draggingTargetIndex = rowRoot.index
                            rowRoot.grabOffsetY = gripMouse.mapToItem(rowRoot, 0, mouse.y).y
                            rowRoot.dragY = 0
                            const sceneY = gripMouse.mapToItem(null, 0, mouse.y).y
                            rowRoot.updateDragFromSceneY(sceneY)
                        }

                        onPositionChanged: mouse => {
                            if (!rowRoot.isDragging)
                                return
                            const sceneY = gripMouse.mapToItem(null, 0, mouse.y).y
                            rowRoot.updateDragFromSceneY(sceneY)
                        }

                        onReleased: {
                            if (rowRoot.isDragging) {
                                const offset = root.draggingTargetIndex - root.draggingFromIndex
                                const id = root.draggingTaskId
                                root.draggingTaskId = ""
                                root.draggingFromIndex = -1
                                root.draggingTargetIndex = -1
                                rowRoot.dragY = 0
                                if (offset !== 0)
                                    rowRoot.moveRequested(id, offset)
                                Qt.callLater(() => {
                                    root.isReorderingByDrag = false
                                })
                            }
                        }

                        onCanceled: {
                            root.draggingTaskId = ""
                            root.draggingFromIndex = -1
                            root.draggingTargetIndex = -1
                            root.isReorderingByDrag = false
                            rowRoot.dragY = 0
                        }
                    }
                }

                TintedIconButton {
                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: "close"
                    bgColor: "transparent"
                    iconColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    hoverColor: Theming.tertiaryContainer
                    hoverIconColor: Theming.tertiaryContainerOn
                    onClicked: {
                        if (!rowRoot.isDeleting && !rowRoot.actionCommitted)
                            scratchDeleteAnimation.start()
                    }
                }
            }
        }
    }

    // Trash task row
    component TrashTaskRow: Rectangle {
        id: trashRowRoot

        property var task: null

        signal restoreRequested(string id)
        signal deleteRequested(string id)

        implicitHeight: Math.max(Math.round(38 * Theming.paddingMultiplier), trashLayout.implicitHeight + Theming.spacingSm * 2)
        radius: Theming.radiusSm
        clip: true
        color: Theming.withAlpha(Theming.surfaceContainerHigh, trashHover.hovered ? MatusConfig.appearance.layerTransparency : 0.3)

        HoverHandler {
            id: trashHover
        }

        RowLayout {
            id: trashLayout

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Theming.spacing
            anchors.rightMargin: Theming.spacing
            spacing: Theming.spacingSm

            MatusIcon {
                text: "delete_outline"
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                font.pixelSize: Theming.iconSizeSm
            }

            Item {
                id: trashTextContainer

                readonly property bool isOverflowing: trashTextContainer.width > 0 && trashTaskLabel.implicitWidth > trashTextContainer.width
                readonly property bool isMarqueeActive: trashHover.hovered && isOverflowing
                property real textFade: 1.0

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: Math.max(22, trashTaskLabel.implicitHeight)
                clip: true

                MatusText {
                    id: trashTaskLabel

                    anchors.verticalCenter: parent.verticalCenter
                    x: 0
                    width: trashTextContainer.isMarqueeActive ? implicitWidth : parent.width
                    opacity: trashTextContainer.textFade
                    text: trashRowRoot.task ? trashRowRoot.task.text : ""
                    size: Theming.fontSizeSmall
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    elide: trashTextContainer.isMarqueeActive ? Text.ElideNone : Text.ElideRight
                    maximumLineCount: 1

                    onTextChanged: {
                        trashMarqueeAnim.stop()
                        trashTextContainer.textFade = 1.0
                        x = 0
                    }
                }

                SequentialAnimation {
                    id: trashMarqueeAnim

                    running: trashTextContainer.isMarqueeActive
                    loops: Animation.Infinite

                    PauseAnimation {
                        duration: 500
                    }

                    NumberAnimation {
                        target: trashTaskLabel
                        property: "x"
                        from: 0
                        to: -(trashTaskLabel.implicitWidth - trashTextContainer.width + 12)
                        duration: Math.max(1200, (trashTaskLabel.implicitWidth - trashTextContainer.width + 12) * 25)
                        easing.type: Easing.Linear
                    }

                    PauseAnimation {
                        duration: 600
                    }

                    NumberAnimation {
                        target: trashTextContainer
                        property: "textFade"
                        from: 1.0
                        to: 0.0
                        duration: MatusMotion.durationFastEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }

                    ScriptAction {
                        script: trashTaskLabel.x = 0
                    }

                    NumberAnimation {
                        target: trashTextContainer
                        property: "textFade"
                        from: 0.0
                        to: 1.0
                        duration: MatusMotion.durationFastEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveStandard
                    }
                }

                Connections {
                    function onHoveredChanged() {
                        if (!trashHover.hovered) {
                            trashMarqueeAnim.stop()
                            trashTextContainer.textFade = 1.0
                            trashTaskLabel.x = 0
                        }
                    }

                    target: trashHover
                }
            }

            // Actions: Restore & Permanent Delete (TintedIconButton)
            RowLayout {
                spacing: 2
                opacity: trashHover.hovered ? 1.0 : 0.4

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                TintedIconButton {
                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: "restore"
                    flat: true
                    onClicked: trashRowRoot.restoreRequested(trashRowRoot.task ? trashRowRoot.task.id : "")
                }

                TintedIconButton {
                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: "close"
                    flat: true
                    hoverColor: Theming.error
                    hoverIconColor: Theming.errorOn
                    onClicked: trashRowRoot.deleteRequested(trashRowRoot.task ? trashRowRoot.task.id : "")
                }
            }
        }
    }

    component ViewStage: Item {
        property bool active: false

        enabled: active
        opacity: active ? 1 : 0
        scale: active ? 1 : 0.97
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }
}

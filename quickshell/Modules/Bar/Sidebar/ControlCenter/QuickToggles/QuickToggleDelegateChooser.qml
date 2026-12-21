pragma ComponentBehavior: Bound

import "QuickToggleCatalog.js" as QuickToggleCatalog
import QtQuick
import qs.Core
import qs.Services

// Delegate root for a quick-toggle grid slot; keeps items alive across edits.
Item {
    id: root

    // Read row via `model` because required `modelData` collides with ListModel's implicit role.
    required property int index
    required property var model

    property int buttonIndex: root.index
    property bool isOpen: root.panel ? Boolean(root.panel.isOpen) : false
    property bool editMode: false
    property bool isUnused: false
    property int pageIndex: 0
    property int gridColumns: 4
    property var panel: null
    property var gridRef: null
    property int entranceTrigger: -1
    property bool isDragging: false
    property real dragOffsetX: 0
    property real dragOffsetY: 0

    readonly property var buttonData: root.model ? {
        "id": root.model.id,
        "type": root.model.type,
        "sizeW": root.model.sizeW,
        "sizeH": root.model.sizeH,
        "layoutX": root.model.layoutX,
        "layoutY": root.model.layoutY,
        "pixelWidth": root.model.pixelWidth
    } : null
    readonly property var catalogSize: root.buttonData ? QuickToggleCatalog.normalizeSize(root.buttonData.type, root.buttonData.sizeW, root.buttonData.sizeH, root.gridColumns) : [1, 1]
    readonly property int effectiveSizeW: root.catalogSize[0]
    readonly property int effectiveSizeH: root.catalogSize[1]
    readonly property string toggleType: root.buttonData ? String(root.buttonData.type ?? "") : ""
    readonly property bool isSliderType: root.toggleType === "volumeSlider" || root.toggleType === "brightnessSlider" || root.toggleType === "micSlider"
    readonly property bool isStandardToggle: !root.isSliderType
    property real baseCellWidth: 98
    property real baseCellHeight: 56
    property real cellSpacing: 6
    property real compactRowHeight: 44
    property var compactToggleTypes: null

    readonly property var gridMetrics: ({
            cellWidth: root.baseCellWidth,
            cellHeight: root.baseCellHeight,
            spacing: root.cellSpacing,
            compactHeight: root.compactRowHeight,
            compactTypes: root.compactToggleTypes
        })

    readonly property var sliderDescriptor: {
        switch (root.toggleType) {
        case "volumeSlider":
            return {
                icon: QuickToggleCatalog.volumeIcon(MatusAudioService.outputVolume, MatusAudioService.outputMuted),
                value: MatusAudioService.outputVolume || 0,
                active: !MatusAudioService.outputMuted && MatusAudioService.outputVolume > 0,
                set: function (val) {
                    MatusAudioService.suppressOsd()
                    MatusAudioService.setOutputVolume(val)
                }
            }
        case "brightnessSlider":
            const bri = MatusDisplayService.brightness || 0
            return {
                icon: bri <= 33 ? "brightness_low" : (bri <= 66 ? "brightness_medium" : "brightness_high"),
                value: bri,
                active: bri > 0,
                set: function (val) {
                    MatusDisplayService.suppressOsd()
                    MatusDisplayService.setBrightness(val)
                }
            }
        case "micSlider":
            return {
                icon: QuickToggleCatalog.micIcon(MatusAudioService.inputVolume, MatusAudioService.inputMuted),
                value: MatusAudioService.inputVolume || 0,
                active: !MatusAudioService.inputMuted && MatusAudioService.inputVolume > 0,
                set: function (val) {
                    MatusAudioService.suppressOsd()
                    MatusAudioService.setInputVolume(val)
                }
            }
        default:
            return {
                icon: "tune",
                value: 50,
                active: true,
                set: function () {}
            }
        }
    }

    readonly property bool hasExplicitGeometry: root.buttonData && root.buttonData.layoutX !== undefined && root.buttonData.layoutY !== undefined
    readonly property var connectedBluetoothDev: (root.toggleType === "bluetooth" && MatusBluetoothService.devices) ? (MatusBluetoothService.devices.values.find(d => d && d.connected) ?? null) : null

    readonly property bool isSquare: root.effectiveSizeW === 0
    readonly property real baseWidth: root.isSquare ? root.baseCellHeight : (root.baseCellWidth * root.effectiveSizeW + root.cellSpacing * Math.max(0, root.effectiveSizeW - 1))
    // Compact slider rows reserve compactRowHeight in the packer; match it to avoid bleeding into the gap below.
    readonly property real baseHeight: root.isSliderType && root.effectiveSizeH === 1 ? root.compactRowHeight : root.baseCellHeight * root.effectiveSizeH + root.cellSpacing * Math.max(0, root.effectiveSizeH - 1)
    readonly property real allocatedWidth: (root.buttonData && root.buttonData.pixelWidth !== undefined && !root.isSquare) ? Number(root.buttonData.pixelWidth) : root.baseWidth
    readonly property bool isSliderInteracting: sliderLoader.item ? (sliderLoader.item.isPressed || sliderLoader.item.isIndicatorVisible) : false
    property real entranceProgress: 1
    readonly property bool entranceRunning: entranceAnim.running || entranceDelay.running

    signal openDialogRequested(string dialogId)
    signal dispatchAfterCloseRequested(var actionFn)

    function replayEntrance() {
        if (root.entranceTrigger < 0)
            return
        const pageActive = root.pageIndex === -1 || !root.panel || root.panel.currentPage === root.pageIndex
        if (!pageActive)
            return
        root.entranceProgress = 0
        entranceDelay.restart()
    }

    function performToggleAction() {
        switch (root.toggleType) {
        case "network":
            MatusNetworkService.toggleWifi()
            break
        case "bluetooth":
            MatusBluetoothService.toggle()
            break
        case "nightLight":
            MatusNightLightService.toggle()
            break
        case "idleInhibitor":
            if (!MatusGamemodeService.checkOsdLock("keepawake"))
                MatusIdleService.toggle()
            break
        case "dnd":
            if (!MatusGamemodeService.checkOsdLock("dnd"))
                MatusNotificationService.toggleDnd()
            break
        case "gameMode":
            MatusGamemodeService.toggle()
            break
        case "powerProfile":
            MatusPowerProfileService.cycleProfile()
            break
        case "screenSnip":
            root.dispatchAfterCloseRequested(() => MatusOverlays.snipRequested(0))
            break
        case "screenRecord":
            if (MatusRecorderService.isRecording)
                MatusRecorderService.stopRecording()
            else
                root.dispatchAfterCloseRequested(() => MatusOverlays.recordRequested(0))
            break
        case "colorPicker":
            root.dispatchAfterCloseRequested(() => MatusOverlays.pickColor())
            break
        case "audio":
        case "volumeSlider":
            MatusAudioService.toggleOutputMute()
            break
        case "mic":
        case "micSlider":
            MatusAudioService.toggleInputMute()
            break
        }
    }

    onEntranceTriggerChanged: root.replayEntrance()

    implicitWidth: root.baseWidth
    implicitHeight: root.baseHeight
    width: root.allocatedWidth
    height: root.baseHeight

    z: root.isDragging || editOverlay.resizing || root.isSliderInteracting ? 100 : 0

    Binding on x {
        when: root.hasExplicitGeometry
        value: editOverlay.resizing ? editOverlay.resizeOriginX : Number(root.buttonData.layoutX)
        restoreMode: Binding.RestoreBindingOrValue
    }

    Binding on y {
        when: root.hasExplicitGeometry
        value: editOverlay.resizing ? editOverlay.resizeOriginY : Number(root.buttonData.layoutY)
        restoreMode: Binding.RestoreBindingOrValue
    }

    Behavior on x {
        enabled: root.hasExplicitGeometry && !root.isDragging && !editOverlay.resizing

        NumberAnimation {
            duration: MatusMotion.durationDefaultEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultEffects
        }
    }

    Behavior on y {
        enabled: root.hasExplicitGeometry && !root.isDragging && !editOverlay.resizing

        NumberAnimation {
            duration: MatusMotion.durationDefaultEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultEffects
        }
    }

    // Ghost block left at the slot while the visual follows the pointer.
    Rectangle {
        anchors.fill: parent
        radius: Theming.radius
        color: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
        visible: root.isDragging
        opacity: 0.5
    }

    QuickToggleStateAdapter {
        id: toggleStateAdapter

        toggleType: root.toggleType
        connectedBluetoothDev: root.connectedBluetoothDev
    }

    // Visual wrapper: follows drag offset and resize preview, plays the entrance.
    Item {
        id: visual

        // Radius handed to the edit overlay's border/grip geometry.
        readonly property real radius: root.isStandardToggle && faceLoader.active ? faceLoader.item.radius : Theming.radiusLg

        width: editOverlay.resizing ? editOverlay.previewWidth : root.width
        height: editOverlay.resizing ? editOverlay.previewHeight : root.height
        scale: (root.isDragging ? 1.05 : 1.0) * (0.92 + 0.08 * root.entranceProgress)
        opacity: {
            if (root.entranceProgress < 1)
                return root.entranceProgress
            if (root.isUnused)
                return 0.5
            if (root.editMode && !root.isDragging)
                return 0.9
            if (root.isDragging)
                return 0.95
            return 1.0
        }

        transform: Translate {
            x: (root.isDragging ? root.dragOffsetX : 0) + ((root.buttonIndex % 3 === 0) ? -18 : (root.buttonIndex % 3 === 1) ? 0 : 18) * (1 - root.entranceProgress)
            y: (root.isDragging ? root.dragOffsetY : 0) + ((root.buttonIndex % 2 === 0) ? -12 : 12) * (1 - root.entranceProgress)
        }

        Behavior on scale {
            enabled: !root.isDragging && !root.entranceRunning

            NumberAnimation {
                duration: MatusMotion.durationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultSpatial
            }
        }

        Behavior on opacity {
            enabled: !root.entranceRunning

            NumberAnimation {
                duration: MatusMotion.durationDefaultEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveDefaultEffects
            }
        }

        // Quick toggle face
        Loader {
            id: faceLoader

            anchors.fill: parent
            active: root.isStandardToggle

            sourceComponent: QuickToggleButton {
                effectiveSizeW: root.effectiveSizeW
                effectiveSizeH: root.effectiveSizeH
                baseCellWidth: root.baseCellWidth
                baseCellHeight: root.baseCellHeight
                cellSpacing: root.cellSpacing
                editMode: root.editMode
                isUnused: root.isUnused
                isDragging: root.isDragging
                resizeDirectionX: editOverlay.directionX
                resizeDirectionY: editOverlay.directionY

                tileState: toggleStateAdapter.state
                settledWidth: root.allocatedWidth
                settledHeight: root.height

                onClicked: root.performToggleAction()
                onIconClicked: root.performToggleAction()
                onOpenMenu: root.openDialogRequested(QuickToggleCatalog.menuDialog(root.toggleType))
            }
        }

        // Slider widget content
        Loader {
            id: sliderLoader

            anchors.fill: parent
            active: root.isSliderType

            sourceComponent: QuickToggleSlider {
                revealActive: root.isOpen
                editMode: root.editMode
                effectiveSizeW: root.effectiveSizeW
                effectiveSizeH: root.effectiveSizeH
                isTopRow: (root.buttonData && root.buttonData.layoutY !== undefined) ? (Number(root.buttonData.layoutY) <= Math.max(0, root.baseCellHeight - root.compactRowHeight)) : false

                trackIcon: root.sliderDescriptor.icon
                value: root.sliderDescriptor.value
                active: root.sliderDescriptor.active
                onMoved: function (val) {
                    root.sliderDescriptor.set(Math.round(val))
                }

                onIconClicked: root.performToggleAction()
                onOpenMenu: root.openDialogRequested(QuickToggleCatalog.menuDialog(root.toggleType))
            }
        }
    }

    // Drag, reorder, resize handle, add/remove badge.
    EditableQuickToggleItem {
        id: editOverlay

        target: root
    }

    Timer {
        id: entranceDelay

        interval: Math.min(Math.max(root.buttonIndex, 0), 15) * Math.round(MatusMotion.durationNormal * 0.06)
        repeat: false
        onTriggered: entranceAnim.restart()
    }

    NumberAnimation {
        id: entranceAnim

        target: root
        property: "entranceProgress"
        from: 0
        to: 1
        duration: MatusMotion.durationNormal
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveDefaultSpatial
    }
}

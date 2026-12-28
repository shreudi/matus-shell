pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar.Sidebar.ControlCenter.Components as Components
import qs.Modules.Bar.Sidebar.ControlCenter.QuickToggles

// Shared Control Center body parameterized for Sidebar and Dashboard hosts.
Item {
    id: root

    property bool isOpen: false
    property bool settingsOpen: false
    property var bar: null
    property var gridConfig: (MatusConfig.sidebar && MatusConfig.sidebar.quickToggles) ? MatusConfig.sidebar.quickToggles : null
    property var defaultPages: MatusConfig.defaultSidebarPages
    property string headerStyle: MatusConfig.sidebar ? MatusConfig.sidebar.headerStyle : "banner"
    property bool fillGridHeight: false
    property bool fadeOnOverflow: false
    property bool scrollableTray: false
    property bool translucentRecordingBg: false
    property real clampedHeight: -1
    property real blurProgress: 0
    property alias editMode: quickGrid.editMode
    property bool _trayOpen: false
    readonly property real naturalHeight: header.implicitHeight + Theming.spacingMd + contentCol.implicitHeight

    signal openDialogRequested(string dialogId)
    signal dispatchAfterCloseRequested(var actionFn)
    signal headerStyleSelected(string style)
    signal closeRequested

    // Ref held while the CC content tree is alive
    MatusServiceRef {
        service: MatusNightLightService
    }

    // Set tray curve before _trayOpen flips so Behavior never reads the previous direction's curve
    Connections {
        function onEditModeChanged() {
            const curve = quickGrid.editMode ? MatusMotion.curveDefaultSpatial : MatusMotion.curveEmphasizedDecel
            scrollableTrayAnim.easing.bezierCurve = curve
            pinnedTrayAnim.easing.bezierCurve = curve
            root._trayOpen = quickGrid.editMode
        }

        target: quickGrid
    }

    // Pin height when clampedHeight >= 0 so MultiEffect blur never resizes mid-fade.
    ColumnLayout {
        id: mainLayout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.clampedHeight >= 0 ? root.clampedHeight : parent.height
        spacing: 0

        layer.enabled: root.blurProgress > 0.001
        layer.smooth: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 32
            blur: root.blurProgress
        }

        // Pinned header
        ControlCenterHeader {
            id: header

            Layout.fillWidth: true
            isOpen: root.isOpen
            editMode: quickGrid.editMode
            settingsOpen: root.settingsOpen
            headerStyle: root.headerStyle
            onEditModeToggled: quickGrid.editMode = !quickGrid.editMode
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
            onCloseRequested: root.closeRequested()
        }

        // Scrollable quick toggle grid viewport
        MatusFadeFlickable {
            id: gridScroll

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: Theming.spacingMd
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            // Gate on settled overflow only when fadeOnOverflow is enabled
            layer.enabled: root.fadeOnOverflow && (quickGrid.naturalHeight > height || recordingSpacer.visible)

            ColumnLayout {
                id: contentCol

                width: gridScroll.width
                spacing: Theming.spacingMd

                QuickToggleGrid {
                    id: quickGrid

                    Layout.fillWidth: true
                    Layout.preferredHeight: quickGrid.implicitHeight
                    config: root.gridConfig
                    defaultPages: root.defaultPages
                    minHeight: root.fillGridHeight ? gridScroll.height : 0
                    isOpen: root.isOpen
                    onOpenDialogRequested: dialogId => root.openDialogRequested(dialogId)
                    onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
                }

                // Scrollable edit-mode tray (Dashboard landscape layout)
                Loader {
                    id: scrollableTrayLoader

                    Layout.fillWidth: true
                    Layout.preferredHeight: root._trayOpen && item ? item.implicitHeight : 0
                    active: root.scrollableTray
                    visible: active && item && (quickGrid.editMode || item.opacity > 0.01 || Layout.preferredHeight > 0.5)
                    sourceComponent: trayComponent

                    Behavior on Layout.preferredHeight {
                        MatusAnim {
                            id: scrollableTrayAnim

                            type: MatusAnim.DefaultSpatial
                        }
                    }
                }

                // Bottom scroll clearance when recording banner overlay is pinned
                Item {
                    id: recordingSpacer

                    Layout.fillWidth: true
                    Layout.preferredHeight: MatusRecorderService.isRecording ? Math.round(60 * Theming.paddingMultiplier) : 0
                    visible: MatusRecorderService.isRecording

                    Behavior on Layout.preferredHeight {
                        MatusAnim {
                            type: MatusAnim.FastSpatial
                        }
                    }
                }
            }
        }

        // Pinned bottom edit-mode tray (Sidebar portrait layout); absorbs its top gap so visible=false never snaps spacing
        Item {
            id: pinnedTraySlot

            Layout.fillWidth: true
            Layout.preferredHeight: root._trayOpen && pinnedTrayLoader.item ? pinnedTrayLoader.item.implicitHeight + Theming.spacingMd : 0
            visible: !root.scrollableTray && Boolean(pinnedTrayLoader.item) && (quickGrid.editMode || pinnedTrayLoader.item.opacity > 0.01 || Layout.preferredHeight > 0.5)
            clip: true

            Behavior on Layout.preferredHeight {
                MatusAnim {
                    id: pinnedTrayAnim

                    type: MatusAnim.DefaultSpatial
                }
            }

            Loader {
                id: pinnedTrayLoader

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: Theming.spacingMd
                height: Math.max(0, parent.height - Theming.spacingMd)
                active: !root.scrollableTray
                sourceComponent: trayComponent
            }
        }
    }

    // Pinned bottom recording overlay banner container
    Rectangle {
        id: recordingContainer

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: recordingBanner.implicitHeight + Theming.spacingSm * 2
        radius: Theming.radiusLg
        color: root.translucentRecordingBg ? Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency) : Theming.surfaceContainerLow
        z: 20

        opacity: MatusRecorderService.isRecording ? 1.0 : 0.0
        visible: opacity > 0.01

        transform: Translate {
            y: MatusRecorderService.isRecording ? 0 : Math.round(24 * Theming.spacingMultiplier)

            Behavior on y {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Components.RecordingSection {
            id: recordingBanner

            anchors.fill: parent
            anchors.margins: Theming.spacingSm
            translucentBg: root.translucentRecordingBg
        }
    }

    Component {
        id: trayComponent

        QuickToggleTray {
            id: toggleTray

            clip: true
            editMode: quickGrid.editMode
            panel: quickGrid
            headerStyle: root.headerStyle
            onHeaderStyleSelected: style => root.headerStyleSelected(style)
            onDoneRequested: quickGrid.editMode = false
            opacity: 0.0
            scale: 0.96

            onOpenDialogRequested: dialogId => root.openDialogRequested(dialogId)
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)

            transform: Translate {
                id: trayTranslate

                y: Math.round(16 * Theming.spacingMultiplier)
            }

            states: State {
                name: "editing"
                when: quickGrid.editMode

                PropertyChanges {
                    toggleTray.opacity: 1.0
                    toggleTray.scale: 1.0
                    trayTranslate.y: 0
                }
            }

            transitions: [
                Transition {
                    from: ""
                    to: "editing"

                    ParallelAnimation {
                        MatusAnim {
                            target: toggleTray
                            property: "opacity"
                            type: MatusAnim.FastEffects
                        }

                        MatusAnim {
                            target: toggleTray
                            property: "scale"
                            type: MatusAnim.FastSpatial
                        }

                        MatusAnim {
                            target: trayTranslate
                            property: "y"
                            type: MatusAnim.FastSpatial
                        }
                    }
                },
                Transition {
                    from: "editing"
                    to: ""

                    ParallelAnimation {
                        MatusAnim {
                            target: toggleTray
                            property: "opacity"
                            type: MatusAnim.FastEffects
                        }

                        MatusAnim {
                            target: toggleTray
                            property: "scale"
                            type: MatusAnim.StandardSmall
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }

                        MatusAnim {
                            target: trayTranslate
                            property: "y"
                            type: MatusAnim.StandardSmall
                            easing.bezierCurve: MatusMotion.curveStandardDecel
                        }
                    }
                }
            ]
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Visual
import qs.Modules.Bar.Sidebar.ControlCenter

// Edit-mode tray of unused toggles pinned outside the scrollable grid; state lives on `panel`.
Item {
    id: root

    required property var panel
    property bool editMode: false
    property string headerStyle: "banner"

    signal openDialogRequested(string dialogId)
    signal dispatchAfterCloseRequested(var actionFn)
    signal headerStyleSelected(string style)
    signal doneRequested

    implicitHeight: visible && trayLoader.active && trayLoader.item ? trayLoader.item.implicitHeight : 0

    // Only the open section's content is built; destroyed with edit mode.
    Loader {
        id: trayLoader

        anchors.left: parent.left
        anchors.right: parent.right
        active: root.editMode || root.opacity > 0.01

        sourceComponent: Column {
            id: trayColumn

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: root.panel.spacing

            // Header style picker lives at the top of the tray stack in edit mode
            HeaderStylePicker {
                width: parent.width
                currentStyle: root.headerStyle
                onStyleSelected: style => root.headerStyleSelected(style)
            }

            // Edit header: names the tray (layout reset lives beside Done below)
            RowLayout {
                width: parent.width
                spacing: Theming.spacing

                MatusText {
                    text: "Layout"
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceVariantOn
                }
            }

            Repeater {
                model: root.panel.traySections

                delegate: Rectangle {
                    id: section

                    required property int index
                    required property var modelData

                    readonly property bool expanded: root.panel.trayExpandedSection === section.modelData.id
                    readonly property real headerHeight: root.panel.traySectionHeaderHeight
                    readonly property real openHeight: section.headerHeight + root.panel.trayBadgeOverhang + section.modelData.height + 10

                    width: parent.width
                    height: section.expanded ? section.openHeight : section.headerHeight
                    implicitHeight: height
                    radius: Theming.radiusLg
                    color: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

                    Behavior on height {
                        NumberAnimation {
                            duration: root.panel.traySectionDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveStandard
                        }
                    }

                    // The whole header opens and closes the section.
                    MouseArea {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: section.headerHeight
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.panel.toggleTraySection(section.modelData.id)
                    }

                    RowLayout {
                        id: sectionHeader

                        anchors.left: parent.left
                        anchors.right: parent.right
                        // Clear of the corner's curve at both ends.
                        anchors.leftMargin: 18
                        anchors.rightMargin: 16
                        anchors.top: parent.top
                        height: section.headerHeight
                        spacing: Theming.spacing

                        MatusIcon {
                            text: section.modelData.icon
                            color: Theming.surfaceOn
                            font.pixelSize: Theming.iconSize
                        }

                        MatusText {
                            text: section.modelData.label
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                            color: Theming.surfaceOn
                        }

                        // What a closed section holds.
                        MatusText {
                            text: section.modelData.items.length
                            size: Theming.fontSizeSmaller
                            color: Theming.surfaceVariantOn
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        MatusIcon {
                            text: "expand_more"
                            color: Theming.surfaceOn
                            font.pixelSize: Theming.iconSize
                            rotation: section.expanded ? 180 : 0

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: root.panel.traySectionDuration
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: MatusMotion.curveStandard
                                }
                            }
                        }
                    }

                    // Clip lives here rather than on section so rounded corners stay intact.
                    Item {
                        id: sectionBody

                        y: section.headerHeight
                        width: parent.width
                        height: Math.max(0, section.height - section.headerHeight)
                        clip: true
                        visible: sectionBody.height > 0

                        Item {
                            id: unusedCanvas

                            // Keep open section's tiles alive until close animation finishes.
                            readonly property bool live: section.expanded || section.height > section.headerHeight + 1

                            y: root.panel.trayBadgeOverhang
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 2 * root.panel.traySectionInset
                            height: section.modelData.height

                            StableQuickToggleModel {
                                id: unusedToggleModel

                                sourceValues: unusedCanvas.live ? section.modelData.items : []
                            }

                            Repeater {
                                model: unusedToggleModel

                                delegate: QuickToggleDelegateChooser {
                                    isOpen: root.panel ? Boolean(root.panel.isOpen) : false
                                    editMode: root.editMode
                                    isUnused: true
                                    baseCellWidth: root.panel.trayCellWidth
                                    baseCellHeight: root.panel.baseCellHeight
                                    cellSpacing: root.panel.spacing
                                    compactRowHeight: root.panel.compactRowHeight
                                    compactToggleTypes: root.panel.compactToggleTypes
                                    pageIndex: root.panel.currentPage
                                    gridColumns: root.panel.columns
                                    panel: root.panel
                                    gridRef: unusedCanvas
                                    entranceTrigger: root.panel.entranceTrigger

                                    onOpenDialogRequested: dialogId => root.openDialogRequested(dialogId)
                                    onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
                                }
                            }
                        }
                    }
                }
            }
            // Control hints banner
            Rectangle {
                width: parent.width
                height: root.panel.traySectionHeaderHeight
                radius: Theming.radiusLg
                color: Theming.primaryContainer

                Row {
                    anchors.centerIn: parent
                    spacing: Theming.spacing

                    MatusIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "touch_app"
                        color: Theming.primaryContainerOn
                        font.pixelSize: Theming.iconSize
                    }

                    MatusText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Drag to reorder and resize • Tap to remove"
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.Medium
                        color: Theming.primaryContainerOn
                    }
                }
            }

            // Layout reset + exit edit mode, equal fill-width halves; resting radius/height match the hints banner above
            RowLayout {
                width: parent.width
                spacing: Theming.spacing

                MatusButton {
                    Layout.fillWidth: true
                    buttonHeight: root.panel.traySectionHeaderHeight
                    restRadius: Theming.radiusLg
                    active: false
                    text: "Reset"
                    textAlignment: Text.AlignHCenter
                    onClicked: root.panel.resetLayout()
                }

                MatusButton {
                    Layout.fillWidth: true
                    buttonHeight: root.panel.traySectionHeaderHeight
                    restRadius: Theming.radiusLg
                    active: true
                    text: "Done"
                    textAlignment: Text.AlignHCenter
                    onClicked: root.doneRequested()
                }
            }
        }
    }
}

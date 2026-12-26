pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.Core
import qs.Components.Visual
import qs.Modules.Bar.Sidebar.Dialogs.Details.Components

Item {
    id: root

    property string logTag: "Aud"
    property string title: "Devices"
    property string deviceIcon: "volume_up"
    property string emptyText: "No devices found"
    property var defaultNode: null
    property var tone: null
    property bool embedded: false
    property bool showMixer: true
    property var filterNodes: function (nodes) {
        return []
    }
    property var setDefault: function (node) {}

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null

    implicitWidth: parent ? parent.width : 0
    implicitHeight: root.embedded ? embeddedCol.implicitHeight : 0

    Component.onCompleted: {
        MatusLogger.log(root.logTag, "Audio device list initialized (" + root.title + ")")
    }

    // Standalone scrollable layout (Sidebar dialog)
    Loader {
        anchors.fill: parent
        active: !root.embedded
        visible: !root.embedded

        sourceComponent: Item {
            MatusFadeFlickable {
                anchors.fill: parent
                anchors.topMargin: Theming.spacingMd
                anchors.bottomMargin: Theming.spacingMd
                anchors.leftMargin: Theming.spacingSm
                anchors.rightMargin: Theming.spacingSm
                contentWidth: width
                contentHeight: standaloneCol.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                fadeTop: false

                // Inset so hover-scaled rows stay inside the clip bounds
                Column {
                    id: standaloneCol

                    x: Theming.spacing
                    width: parent.width - 2 * Theming.spacing
                    spacing: Theming.spacingMd

                    DeviceSections {}
                }
            }
        }
    }

    // Embedded inline layout (Hub Audio page)
    Column {
        id: embeddedCol

        visible: root.embedded
        width: root.width
        spacing: Theming.spacingMd

        DeviceSections {}
    }

    component DeviceSections: Column {
        width: parent ? parent.width : 0
        spacing: Theming.spacingMd

        // Devices section
        Column {
            width: parent.width
            spacing: 2 * Theming.spacingXs

            DeviceListSectionHeader {
                visible: root.title !== ""
                tone: root.effTone
                label: root.title
            }

            Repeater {
                id: deviceRepeater

                model: {
                    if (!Pipewire.ready)
                        return []

                    const devices = root.filterNodes(Pipewire.nodes.values)
                    var def = root.defaultNode
                    if (def) {
                        var idx = devices.findIndex(n => {
                            return n === def
                        })
                        if (idx > 0) {
                            devices.splice(idx, 1)
                            devices.unshift(def)
                        }
                    }
                    return devices
                }

                delegate: DeviceListRow {
                    id: deviceDelegate

                    required property var modelData
                    required property int index
                    readonly property bool isDefault: root.defaultNode && root.defaultNode === modelData

                    tone: root.effTone
                    first: index === 0
                    last: index === deviceRepeater.count - 1
                    active: deviceDelegate.isDefault
                    interactive: !deviceDelegate.isDefault
                    iconText: root.deviceIcon
                    title: deviceDelegate.modelData.description || deviceDelegate.modelData.name || "Unknown Device"
                    onClicked: {
                        MatusLogger.log(root.logTag, "Selecting device: " + (deviceDelegate.modelData.description || deviceDelegate.modelData.name))
                        root.setDefault(deviceDelegate.modelData)
                    }
                }
            }

            // Empty hint when no devices exist
            MatusText {
                visible: deviceRepeater.count === 0
                width: parent.width
                topPadding: Theming.spacingSm
                bottomPadding: Theming.spacing
                leftPadding: Theming.spacing
                text: root.emptyText
                color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
                size: Theming.fontSizeSmaller
                opacity: Theming.opacityHint
            }
        }

        // Volume mixer section (work in progress)
        DeviceListSectionHeader {
            visible: root.showMixer
            tone: root.effTone
            label: "Volume mixer"
        }

        // Volume mixer placeholder
        Item {
            visible: root.showMixer
            width: parent.width
            implicitHeight: 44 * Theming.paddingMultiplier

            Row {
                anchors.centerIn: parent
                spacing: Theming.spacing

                MatusIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "handyman"
                    color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
                    font.pixelSize: Theming.iconSize
                    opacity: Theming.opacityHint
                }

                MatusText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Work in progress"
                    color: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
                    size: Theming.fontSizeSmall
                    opacity: Theming.opacityHint
                }
            }
        }
    }
}

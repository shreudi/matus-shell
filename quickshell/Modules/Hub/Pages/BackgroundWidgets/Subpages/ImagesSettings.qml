pragma ComponentBehavior: Bound

import "EntryList.js" as EntryList
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    readonly property var _shapeModel: MatusWidgetRegistry.imageShapes
    readonly property var _entries: MatusConfig.backgroundWidgets.customImage.images || []
    property int _idCounter: 0

    // Legacy shapes removed from the curated list stay selectable as-is instead of falling back to index 0
    function _shapeModelFor(shape) {
        var s = shape || "Rounded"
        for (var i = 0; i < root._shapeModel.length; i++) {
            if (root._shapeModel[i].value === s)
                return root._shapeModel
        }
        return root._shapeModel.concat([
            {
                "value": s,
                "text": s + " (legacy)"
            }
        ])
    }

    function _shapeIndexFor(shape, model) {
        var s = shape || "Rounded"
        for (var i = 0; i < model.length; i++) {
            if (model[i].value === s)
                return i
        }
        return 0
    }

    function _entryFileName(entry) {
        return EntryList.entryFileName(entry)
    }

    function _commitEntry(id, patch) {
        MatusConfig.backgroundWidgets.customImage.images = EntryList.commitEntry(MatusConfig.backgroundWidgets.customImage.images, id, patch)
    }

    function _addEntry(path, shape) {
        root._idCounter++
        MatusConfig.backgroundWidgets.customImage.images = EntryList.addEntry(MatusConfig.backgroundWidgets.customImage.images, EntryList.makeId(root._idCounter), {
            path: path || "",
            size: 200,
            shape: shape || "Rounded",
            cornerRadius: 24,
            x: -1,
            y: -1
        })
        MatusConfig.backgroundWidgets.customImage.enabled = true
        MatusLogger.log("Set", "Custom image added")
    }

    function _removeEntry(id) {
        var remaining = EntryList.removeEntry(MatusConfig.backgroundWidgets.customImage.images, id)
        MatusConfig.backgroundWidgets.customImage.images = remaining
        if (remaining.length === 0)
            MatusConfig.backgroundWidgets.customImage.enabled = false
        MatusLogger.log("Set", "Custom image removed")
    }

    function _browseFor(entry) {
        MatusYadService.pick({
            title: "Select Widget Image",
            fileFilter: "Images | *.png *.jpg *.jpeg *.webp *.avif *.bmp *.gif *.tiff *.tif",
            preview: true
        }, function (path) {
            if (path && path !== "") {
                if (entry)
                    root._commitEntry(entry.id, {
                        path: path
                    })
                else
                    root._addEntry(path)
                MatusLogger.log("Set", "Custom image path: " + path)
            }
        })
    }

    title: "Custom Images Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "Configuration"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.customImage.enabled"
        iconName: "visibility"
        title: "Custom images on desktop"
        subtitle: "Display pinned photos on your desktop wallpaper"
        active: MatusConfig.backgroundWidgets.customImage.enabled
        checked: MatusConfig.backgroundWidgets.customImage.enabled
    }

    MatusConnectedRow {
        visible: root._entries.length > 0
        interactive: false
        iconName: "add_photo_alternate"
        title: "Add pinned image"
        subtitle: "Pin a new photo to the desktop canvas"
        active: true

        rightChildren: [
            MatusButton {
                size: MatusButton.Size.S
                text: "Add Image"
                iconName: "add"
                showIcon: true
                onClicked: root._browseFor(null)
            }
        ]
    }

    HubSectionHeader {
        text: "Pinned Images (" + root._entries.length + ")"
    }

    // Empty state card
    HubEmptyStateCard {
        visible: root._entries.length === 0
        Layout.fillWidth: true
        iconName: "collections"
        title: "No images pinned to desktop"
        hint: "Browse for a photo to pin on your desktop, then drag it into place in edit mode"
        buttonText: "Add Image"
        onCtaClicked: root._browseFor(null)
    }
    // Dynamic Image Cards
    Repeater {
        model: ScriptModel {
            objectProp: "id"
            values: root._entries
        }

        delegate: ColumnLayout {
            id: entryCard

            required property var modelData
            required property int index

            Layout.fillWidth: true
            // First card sits directly under the section header like the empty state
            Layout.topMargin: entryCard.index > 0 ? Theming.spacingMd : 0
            spacing: Math.round(2 * Theming.spacingMultiplier)

            // Header segment: thumbnail preview, filename, browse, delete
            MatusConnectedRect {
                id: entryHeader

                Layout.fillWidth: true
                first: true
                implicitHeight: headerRow.implicitHeight + Math.round(24 * Theming.paddingMultiplier)

                RowLayout {
                    id: headerRow

                    anchors.fill: parent
                    anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                    spacing: Theming.spacingMd

                    // Thumbnail masked by the entry's real shape (Rounded stays a plain round-rect)
                    ClippingRectangle {
                        Layout.preferredWidth: Math.round(48 * Theming.paddingMultiplier)
                        Layout.preferredHeight: Math.round(48 * Theming.paddingMultiplier)
                        visible: (entryCard.modelData.shape || "Rounded") === "Rounded"
                        radius: Theming.radiusSm
                        color: Theming.surfaceContainerHigh

                        Image {
                            anchors.fill: parent
                            source: (entryCard.modelData.path && entryCard.modelData.path !== "") ? (entryCard.modelData.path.startsWith("/") ? "file://" + entryCard.modelData.path : entryCard.modelData.path) : ""
                            fillMode: Image.PreserveAspectCrop
                            cache: false
                            sourceSize: Qt.size(96, 96)
                            visible: entryCard.modelData.path && entryCard.modelData.path !== ""
                        }

                        MatusIcon {
                            anchors.centerIn: parent
                            visible: !entryCard.modelData.path || entryCard.modelData.path === ""
                            text: "add_photo_alternate"
                            color: entryHeader.effTone ? entryHeader.effTone.acc : Theming.primary
                            font.pixelSize: Math.round(24 * Theming.fontMultiplier)
                        }
                    }

                    // Loader-gated like CustomImageWidget so Rounded _entries never allocate the shape mask
                    Loader {
                        Layout.preferredWidth: Math.round(48 * Theming.paddingMultiplier)
                        Layout.preferredHeight: Math.round(48 * Theming.paddingMultiplier)
                        active: (entryCard.modelData.shape || "Rounded") !== "Rounded"

                        sourceComponent: Component {
                            ClippingMaterialShape {
                                anchors.fill: parent
                                shape: entryCard.modelData.shape
                                color: Theming.surfaceContainerHigh

                                Image {
                                    anchors.fill: parent
                                    source: (entryCard.modelData.path && entryCard.modelData.path !== "") ? (entryCard.modelData.path.startsWith("/") ? "file://" + entryCard.modelData.path : entryCard.modelData.path) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                    sourceSize: Qt.size(96, 96)
                                    visible: entryCard.modelData.path && entryCard.modelData.path !== ""
                                }

                                MatusIcon {
                                    anchors.centerIn: parent
                                    visible: !entryCard.modelData.path || entryCard.modelData.path === ""
                                    text: "add_photo_alternate"
                                    color: entryHeader.effTone ? entryHeader.effTone.acc : Theming.primary
                                    font.pixelSize: Math.round(24 * Theming.fontMultiplier)
                                }
                            }
                        }
                    }

                    // Filename
                    MatusText {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: root._entryFileName(entryCard.modelData)
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.Medium
                        color: entryHeader.effTone ? entryHeader.effTone.on : Theming.surfaceOn
                        elide: Text.ElideRight
                    }

                    // Browse image button
                    MatusButton {
                        Layout.alignment: Qt.AlignVCenter
                        size: MatusButton.Size.S
                        text: "Browse"
                        iconName: "folder_open"
                        onClicked: root._browseFor(entryCard.modelData)
                    }

                    // Delete button
                    MatusIconButton {
                        Layout.alignment: Qt.AlignVCenter
                        buttonSize: Theming.iconCircleSize
                        iconSize: Theming.iconSizeSm
                        iconName: "delete"
                        bgColor: entryHeader.effTone ? entryHeader.effTone.bg : Theming.surfaceContainerHighest
                        iconColor: entryHeader.effTone ? entryHeader.effTone.on : Theming.surfaceOn
                        hoverColor: Theming.errorContainer
                        hoverIconColor: Theming.errorContainerOn
                        onClicked: root._removeEntry(entryCard.modelData.id)
                    }
                }
            }

            // Shape picker grid
            HubShapePicker {
                shapes: root._shapeModelFor(entryCard.modelData.shape)
                currentValue: entryCard.modelData.shape || "Rounded"
                onSelected: function (value) {
                    root._commitEntry(entryCard.modelData.id, {
                        shape: value
                    })
                }
            }

            // Sizing slider
            MatusSliderRow {
                id: sizeSlider

                Layout.fillWidth: true
                mode: MatusSliderRow.Mode.Title
                title: "Image size"
                iconName: "photo_size_select_large"
                updateOnRelease: true
                value: entryCard.modelData.size !== undefined ? entryCard.modelData.size : 200
                minValue: 80
                maxValue: 400
                unit: " px"
                defaultValue: 200
                onSliderValueChanged: function (newVal) {
                    root._commitEntry(entryCard.modelData.id, {
                        size: newVal
                    })
                }
                onResetClicked: {
                    root._commitEntry(entryCard.modelData.id, {
                        size: 200
                    })
                    sizeSlider.value = Qt.binding(function () {
                        return entryCard.modelData.size !== undefined ? entryCard.modelData.size : 200
                    })
                    MatusLogger.log("Set", "Custom image size reset to 200px")
                }
            }

            // Corner radius slider (when shape is Rounded)
            MatusSliderRow {
                id: radiusSlider

                Layout.fillWidth: true
                visible: (entryCard.modelData.shape || "Rounded") === "Rounded"
                mode: MatusSliderRow.Mode.Title
                title: "Corner radius"
                iconName: "rounded_corner"
                updateOnRelease: true
                value: entryCard.modelData.cornerRadius !== undefined ? entryCard.modelData.cornerRadius : 24
                minValue: 0
                maxValue: 64
                unit: " px"
                defaultValue: 24
                onSliderValueChanged: function (newVal) {
                    root._commitEntry(entryCard.modelData.id, {
                        cornerRadius: newVal
                    })
                }
                onResetClicked: {
                    root._commitEntry(entryCard.modelData.id, {
                        cornerRadius: 24
                    })
                    radiusSlider.value = Qt.binding(function () {
                        return entryCard.modelData.cornerRadius !== undefined ? entryCard.modelData.cornerRadius : 24
                    })
                    MatusLogger.log("Set", "Custom image corner radius reset to 24px")
                }
            }

            // Scale slider
            MatusSliderRow {
                id: scaleSlider

                Layout.fillWidth: true
                last: true
                mode: MatusSliderRow.Mode.Title
                title: "Scale"
                iconName: "aspect_ratio"
                updateOnRelease: true
                value: Math.round(((entryCard.modelData.scale !== undefined && entryCard.modelData.scale > 0) ? entryCard.modelData.scale : 1.0) * 100)
                minValue: 50
                maxValue: 200
                unit: "%"
                defaultValue: 100
                onSliderValueChanged: function (newVal) {
                    root._commitEntry(entryCard.modelData.id, {
                        scale: newVal / 100
                    })
                }
                onResetClicked: {
                    root._commitEntry(entryCard.modelData.id, {
                        scale: 1.0
                    })
                    scaleSlider.value = Qt.binding(function () {
                        return Math.round(((entryCard.modelData.scale !== undefined && entryCard.modelData.scale > 0) ? entryCard.modelData.scale : 1.0) * 100)
                    })
                    MatusLogger.log("Set", "Custom image scale reset to 100%")
                }
            }
        }
    }
}

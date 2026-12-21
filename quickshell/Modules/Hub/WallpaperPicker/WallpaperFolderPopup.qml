pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Visual

WallpaperPopupCard {
    id: root

    signal addFolderRequested
    signal removeFolderRequested
    signal closeRequested

    minWidth: Math.round(290 * Theming.paddingMultiplier)

    MatusText {
        text: "Wallpaper folders"
        size: Theming.fontSizeSmaller
        color: root.effTone.onVariant
        weight: MatusText.Weight.Medium
        Layout.leftMargin: Theming.spacingSm
    }

    // Folder list
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        Repeater {
            model: MatusWallpaperService.directoryModel.length > 0 ? MatusWallpaperService.directoryModel : [
                {
                    text: "Default (~/Pictures/Wallpapers)",
                    value: ""
                }
            ]

            WallpaperPopupRow {
                id: folderRow

                required property var modelData
                required property int index

                readonly property bool _hasDirs: MatusWallpaperService.directoryModel.length > 0
                readonly property bool _isCurrentDir: _hasDirs && MatusWallpaperService.selectedDirectoryIndex === folderRow.index

                rowHeight: Math.round(38 * Theming.paddingMultiplier)
                iconName: _isCurrentDir ? "folder_open" : "folder"
                iconFill: _isCurrentDir ? 1.0 : 0.0
                text: modelData.text
                elideMode: Text.ElideMiddle
                active: _isCurrentDir
                enabled: _hasDirs
                tone: root.effTone
                onClicked: {
                    if (_hasDirs) {
                        MatusWallpaperService.selectDirectory(folderRow.index)
                        root.closeRequested()
                    }
                }
            }
        }
    }

    MatusDivider {
        Layout.fillWidth: true
        Layout.topMargin: Theming.spacingXs
        Layout.bottomMargin: Theming.spacingXs
    }

    // Folder actions: Add & Remove
    RowLayout {
        Layout.fillWidth: true
        spacing: Theming.spacingSm

        MatusButton {
            Layout.fillWidth: true
            size: MatusButton.Size.S
            iconName: "create_new_folder"
            text: "Add folder"
            customColor: root.effTone.acc
            customTextColor: root.effTone.accOn
            onClicked: {
                root.addFolderRequested()
                root.closeRequested()
            }
        }

        MatusButton {
            Layout.fillWidth: true
            size: MatusButton.Size.S
            iconName: "folder_delete"
            text: "Remove"
            customColor: Theming.secondaryContainer
            customTextColor: Theming.secondaryContainerOn
            enabled: MatusWallpaperService.directoryModel.length > 0
            onClicked: {
                root.removeFolderRequested()
                root.closeRequested()
            }
        }
    }
}

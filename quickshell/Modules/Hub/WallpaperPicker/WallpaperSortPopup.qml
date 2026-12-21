pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Visual

WallpaperPopupCard {
    id: root

    property int activeProvider: WallpaperPickerTypes.Provider.Local
    property int weMode: WallpaperPickerTypes.WeMode.Installed
    property int activeSort: 0
    property int activeCategory: 0
    readonly property bool _isWe: root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine
    readonly property bool _isWeInstalled: root._isWe && root.weMode === WallpaperPickerTypes.WeMode.Installed
    readonly property bool _isWeWorkshop: root._isWe && root.weMode === WallpaperPickerTypes.WeMode.Workshop
    readonly property string _sortSectionTitle: root._isWeWorkshop ? "Workshop category" : "Sort wallpapers"
    readonly property var _sortOptions: {
        if (root._isWeWorkshop) {
            return [
                {
                    text: "Trending",
                    icon: "local_fire_department"
                },
                {
                    text: "Top Rated",
                    icon: "thumb_up"
                },
                {
                    text: "Newest",
                    icon: "fiber_new"
                },
                {
                    text: "Most Subscribed",
                    icon: "groups"
                },
                {
                    text: "Recently Updated",
                    icon: "update"
                }
            ]
        }
        if (root._isWeInstalled) {
            return [
                {
                    text: "Name (A to Z)",
                    icon: "sort_by_alpha"
                },
                {
                    text: "Name (Z to A)",
                    icon: "sort_by_alpha"
                }
            ]
        }
        return [
            {
                text: "Date added (newest first)",
                icon: "schedule"
            },
            {
                text: "Date added (oldest first)",
                icon: "history"
            },
            {
                text: "Name (A to Z)",
                icon: "sort_by_alpha"
            },
            {
                text: "Name (Z to A)",
                icon: "sort_by_alpha"
            },
            {
                text: "Size (largest first)",
                icon: "swap_vert"
            },
            {
                text: "Size (smallest first)",
                icon: "swap_vert"
            }
        ]
    }
    readonly property var _categoryOptions: {
        if (root._isWe) {
            return [
                {
                    text: "All",
                    icon: "grid_view"
                },
                {
                    text: "Scenes",
                    icon: "animation"
                },
                {
                    text: "Videos",
                    icon: "movie"
                }
            ]
        }
        if (MatusConfig.wallpaper.parallaxEnabled) {
            return [
                {
                    text: "All",
                    icon: "grid_view"
                },
                {
                    text: "Static",
                    icon: "image"
                }
            ]
        }
        return [
            {
                text: "All",
                icon: "grid_view"
            },
            {
                text: "Static",
                icon: "image"
            },
            {
                text: "GIF",
                icon: "animation"
            },
            {
                text: "Video",
                icon: "movie"
            }
        ]
    }

    signal sortSelected(int index)
    signal categorySelected(int index)
    signal closeRequested

    minWidth: Math.round(330 * Theming.paddingMultiplier)

    // Category filter chips
    MatusText {
        text: root._isWeWorkshop ? "Workshop type" : "Category"
        size: Theming.fontSizeSmaller
        color: root.effTone.onVariant
        weight: MatusText.Weight.Medium
        Layout.leftMargin: Theming.spacingSm
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theming.spacingSm

        Repeater {
            model: root._categoryOptions

            MatusChip {
                id: catChip

                required property var modelData
                required property int index

                Layout.fillWidth: true
                size: MatusChip.Size.S
                textAlignment: Text.AlignHCenter
                iconName: catChip.modelData.icon
                text: catChip.modelData.text
                active: root.activeCategory === catChip.index
                tone: root.effTone
                onClicked: {
                    root.categorySelected(catChip.index)
                    if (root._isWeWorkshop)
                        root.closeRequested()
                }
            }
        }
    }

    MatusDivider {
        Layout.fillWidth: true
        Layout.topMargin: Theming.spacingXs
        Layout.bottomMargin: Theming.spacingXs
    }

    // Section title
    MatusText {
        text: root._sortSectionTitle
        size: Theming.fontSizeSmaller
        color: root.effTone.onVariant
        weight: MatusText.Weight.Medium
        Layout.leftMargin: Theming.spacingSm
    }

    // Sort options list
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        Repeater {
            model: root._sortOptions

            WallpaperPopupRow {
                id: sortRow

                required property var modelData
                required property int index

                iconName: modelData.icon
                text: modelData.text
                active: root.activeSort === sortRow.index
                tone: root.effTone
                onClicked: {
                    root.sortSelected(sortRow.index)
                    root.closeRequested()
                }
            }
        }
    }
}

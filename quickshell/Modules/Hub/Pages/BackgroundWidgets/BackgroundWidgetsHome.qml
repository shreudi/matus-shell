pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.BackgroundWidgets.Components as BWComponents

// Global controls and category card grid for background widgets
HubPageBase {
    id: root

    title: "Background Widgets"

    BWComponents.BackgroundWidgetPreviewCatalog {
        id: previewCatalog
    }

    // Global controls
    HubSectionHeader {
        text: "Global controls"
    }

    // Global controls column: enable toggle and remove-all as one connected group
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theming.spacingMultiplier)

        BWComponents.BackgroundWidgetsGeneral {
            Layout.fillWidth: true
        }

        BWComponents.BackgroundWidgetRemoveAllRow {
            Layout.fillWidth: true
            onConfirmed: MatusWidgetRegistry.removeAll()
        }
    }

    // Global styles
    HubSectionHeader {
        text: "Global styles"
    }

    BWComponents.BackgroundWidgetsGlobalStyles {
        Layout.fillWidth: true
    }

    // Widget category grid
    HubSectionHeader {
        text: "Widget categories"
    }

    GridLayout {
        Layout.fillWidth: true
        columns: width > Math.round(560 * Theming.paddingMultiplier) ? 2 : 1
        columnSpacing: Math.round(10 * Theming.spacingMultiplier)
        rowSpacing: Math.round(10 * Theming.spacingMultiplier)

        Repeater {
            model: MatusWidgetRegistry.categories()

            delegate: BWComponents.BackgroundWidgetCategoryCard {
                required property var modelData

                categoryName: modelData.name
                itemCount: modelData.name === "Images" ? MatusWidgetRegistry.imageShapes.length : MatusWidgetRegistry.entriesForCategory(modelData.name).length
                representativeEntry: MatusWidgetRegistry.get(modelData.name === "Images" ? "customImage" : previewCatalog.representative(modelData.name))
                catalog: previewCatalog
                previewsLive: true
                onActivated: root.hubState.openSubPage("widgets/category/" + categoryName)
            }
        }
    }
}

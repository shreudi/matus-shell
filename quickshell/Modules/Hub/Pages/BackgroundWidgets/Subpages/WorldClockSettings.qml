pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub.Components
import qs.Modules.Bar.Popout.Dashboard.Clock

HubPageBase {
    id: root

    readonly property var _backdropModel: [
        {
            "text": "Wallpaper",
            "value": "wallpaper"
        },
        {
            "text": "Material",
            "value": "material"
        },
        {
            "text": "Blur",
            "value": "blur"
        }
    ]

    readonly property bool _materialMode: MatusConfig.backgroundWidgets.clock.world.style === "material"

    function _backdropIndex(): int {
        const s = MatusConfig.backgroundWidgets.clock.world.style || "material"
        for (let i = 0; i < root._backdropModel.length; i++) {
            if (root._backdropModel[i].value === s)
                return i
        }
        return 1
    }

    title: "World Clock Settings"
    isSubPage: true

    HubSectionHeader {
        first: true
        text: "World Clock"
    }

    MatusToggleRow {
        configKey: "backgroundWidgets.clock.world.enabled"
        iconName: "public"
        title: "World clock"
        subtitle: "Synced with the Dashboard world clock cities"
        active: MatusConfig.backgroundWidgets.clock.world.enabled
        checked: MatusConfig.backgroundWidgets.clock.world.enabled
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.world.enabled
        iconName: "edit_location_alt"
        title: "Edit cities"
        subtitle: "Choose and reorder synced world clock cities"
        active: true
        onClicked: worldClockEditor.open()

        rightChildren: [
            MatusIcon {
                text: "chevron_right"
                font.pixelSize: Theming.iconSizeMd
                color: Theming.surfaceVariantOn
            }
        ]
    }

    MatusConnectedRow {
        visible: MatusConfig.backgroundWidgets.clock.world.enabled
        interactive: false
        iconName: "blur_on"
        title: "Widget backdrop"
        subtitle: "Wallpaper, frosted Blur, or solid Material surface"
        active: true

        rightChildren: [
            MatusConnectedButton {
                model: root._backdropModel
                currentIndex: root._backdropIndex()
                onSelected: function (index) {
                    MatusConfig.backgroundWidgets.clock.world.style = root._backdropModel[index].value
                    MatusLogger.log("Set", "World clock backdrop: " + root._backdropModel[index].value)
                }
            }
        ]
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.world.enabled && root._materialMode
        iconName: "palette"
        title: "Card background"
        subtitle: "Matugen role for the outer card surface"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.world.backgroundColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.world.backgroundColor = value
            MatusLogger.log("Set", "World clock background: " + value)
        }
    }

    ColorPaletteGrid {
        visible: MatusConfig.backgroundWidgets.clock.world.enabled
        iconName: "palette"
        title: "Primary city accent"
        subtitle: "Matugen role highlighting the first city's time"
        model: Theming.singleRoles
        currentKey: MatusConfig.backgroundWidgets.clock.world.accentColor
        onPicked: function (value) {
            MatusConfig.backgroundWidgets.clock.world.accentColor = value
            MatusLogger.log("Set", "World clock accent: " + value)
        }
    }

    // World clock editor modal
    WorldClockModal {
        id: worldClockEditor

        visible: false
        targetScreen: root.Window.window ? root.Window.window.screen : null
    }
}

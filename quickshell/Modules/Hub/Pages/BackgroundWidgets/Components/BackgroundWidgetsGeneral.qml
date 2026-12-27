pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Rows

// Shared global enable toggle for background widgets
ColumnLayout {
    id: root

    property var tone: null

    spacing: Math.round(2 * Theming.spacingMultiplier)

    // Master enable toggle
    MatusToggleRow {
        Layout.fillWidth: true
        first: true
        tone: root.tone
        configKey: "backgroundWidgets.enabled"
        iconName: "widgets"
        title: "Enable background widgets"
        subtitle: MatusConfig.backgroundWidgets.enabled ? "Load background widgets on the desktop" : "All background widgets disabled"
        active: MatusConfig.backgroundWidgets.enabled
        checked: MatusConfig.backgroundWidgets.enabled
    }
}

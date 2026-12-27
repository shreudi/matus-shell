pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows

// Toggle row with an optional per-field reset action for Hyprland overrides.
MatusConnectedRow {
    id: root

    property bool checked: false
    property bool isOverridden: false

    signal toggled
    signal resetClicked

    active: root.checked
    clickSound: root.checked ? "ui-toggle-off" : "ui-toggle-on"
    isPressed: root.interactive && root.enabled && (root._rowPressed || toggleSwitch.pressed)
    onClicked: root.toggled()

    rightChildren: [
        MatusResetButton {
            tone: root.effTone
            isModified: root.isOverridden
            onClicked: root.resetClicked()
            visible: true
            opacity: root.isOverridden ? (hovered ? 1 : Theming.opacityHint) : 0
            enabled: root.isOverridden && root.enabled
        },
        MatusToggleSwitch {
            id: toggleSwitch

            tone: root.effTone
            checked: root.checked
            soundEnabled: root.soundEnabled
            onToggled: root.toggled()
        }
    ]
}

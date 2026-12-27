pragma ComponentBehavior: Bound

import QtQuick
import qs.Components.Buttons
import qs.Components.Rows

// Toggle row for Hyprland window appearance overrides.
MatusConnectedRow {
    id: root

    property bool checked: false

    signal toggled

    active: root.checked
    clickSound: root.checked ? "ui-toggle-off" : "ui-toggle-on"
    isPressed: root.interactive && root.enabled && (root._rowPressed || toggleSwitch.pressed)
    onClicked: root.toggled()

    rightChildren: [
        MatusToggleSwitch {
            id: toggleSwitch

            tone: root.effTone
            checked: root.checked
            soundEnabled: root.soundEnabled
            onToggled: root.toggled()
        }
    ]
}

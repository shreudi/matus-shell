import QtQuick
import qs.Core
import qs.Components.Buttons

MatusConnectedRow {
    id: root

    property bool checked: false
    // Opt-in config path for direct toggle commits.
    property string configKey: ""

    signal toggled

    // Controlled row: never write checked imperatively or the caller's binding breaks.
    function toggle() {
        if (root.configKey) {
            const next = !MatusConfig.pathValue(root.configKey)
            MatusConfig.commitPathValue(root.configKey, next)
        }
        root.toggled()
    }

    active: root.checked
    clickSound: root.checked ? "ui-toggle-off" : "ui-toggle-on"
    isPressed: root.interactive && root.enabled && (root._rowPressed || toggleSwitch.pressed)
    onClicked: root.toggle()

    rightChildren: [
        MatusToggleSwitch {
            id: toggleSwitch

            tone: root.effTone
            checked: root.checked
            soundEnabled: root.soundEnabled
            onToggled: root.toggle()
        }
    ]
}

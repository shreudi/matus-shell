pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Overlays
import qs.Components.Rows

// Shared "Remove all widgets" row with confirmation popup
MatusConnectedRow {
    id: root

    readonly property bool confirmOpen: removeAllPopup.isOpen

    signal confirmed

    function close() {
        removeAllPopup.close()
    }

    last: true
    interactive: false
    active: true
    iconName: "layers_clear"
    title: "Remove all widgets"
    subtitle: "Fully clears the desktop canvas for a clean slate. Re-add widgets individually at any time."

    rightChildren: [
        MatusConnectedButton {
            tone: root.tone
            model: [
                {
                    "text": "Remove all"
                }
            ]
            currentIndex: -1
            onSelected: removeAllPopup.show()
        }
    ]

    // Destructive-canvas-clear confirmation (hidden holder avoids extra layout gap)
    Item {
        visible: false

        MatusConfirmPopup {
            id: removeAllPopup

            bar: ({
                    "screen": QsWindow.window ? QsWindow.window.screen : Quickshell.screens[0]
                })
            confirmColor: Theming.error
            confirmTextColor: Theming.errorOn
            title: "Remove all widgets"
            subtitle: "This clears the entire desktop canvas"
            description: "Every widget and the audio visualiser will be fully removed from the desktop. Re-add the ones you want from the categories above."
            confirmLabel: "Remove all"
            onConfirmed: root.confirmed()
        }
    }
}

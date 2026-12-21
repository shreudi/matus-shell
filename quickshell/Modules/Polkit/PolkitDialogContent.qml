pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Overlays

Item {
    id: root

    readonly property alias authWindowVisible: authWindow.visible

    Component.onCompleted: {
        authWindow.visible = true
        authCard.forceFocusInput()
    }

    MatusFloatingWindow {
        id: authWindow

        title: "Authentication"
        visible: false
        implicitWidth: authCard.implicitWidth + Theming.spacingXl * 2
        implicitHeight: authCard.implicitHeight + Theming.spacingXl * 2

        PolkitAuthCard {
            id: authCard

            anchors.fill: parent
            anchors.margins: Theming.spacingXl
            isOpen: authWindow.visible

            onCancelled: authWindow.close()
        }
    }

    Connections {
        function onIsActiveChanged() {
            if (!MatusPolkitService.isActive)
                authWindow.close()
        }

        target: MatusPolkitService
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Item {
    id: root

    readonly property var _barScreen: Quickshell.screens[0]

    Variants {
        model: Quickshell.screens

        ShellWindow {
            required property var modelData

            screen: modelData
            shellScreen: modelData
            barScreen: root._barScreen
        }
    }
}

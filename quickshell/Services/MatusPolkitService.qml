pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Polkit
import qs.Core

Item {
    id: root

    readonly property alias agent: polkitAgent
    readonly property bool isActive: polkitAgent.isActive
    readonly property var activeFlow: polkitAgent.flow
    readonly property bool isRegistered: polkitAgent.isRegistered

    Component.onCompleted: {
        MatusLogger.log("PK", "Agent initialized on D-Bus path: " + polkitAgent.path)
    }

    PolkitAgent {
        id: polkitAgent
    }
}

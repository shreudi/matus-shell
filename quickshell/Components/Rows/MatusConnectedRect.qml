import "ConnectedRowLayout.js" as ConnectedRowLayout
import QtQuick
import Quickshell
import qs.Core
import qs.Components.Animations

Rectangle {
    id: root

    property bool first: false
    property bool last: false
    // Standalone (non-group) rows keep the plain card radius.
    property bool connected: true
    property real standaloneRadius: root.radius > 0 ? root.radius : Theming.radius
    property var tone: null
    property bool isPressed: false
    property real effectiveRadius: root.radius > 0 ? root.radius : Theming.radiusLg

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property real pressRadius: Theming.radiusMultiplier > 0 ? Math.min(root.height / 2, Math.round(28 * Theming.radiusMultiplier)) : 0

    property var _prevRow: null
    property var _nextRow: null
    property var _trackedParent: null

    readonly property bool _isConnectedRect: true
    readonly property bool _prevPressed: root.connected && (root._prevRow?.isPressed ?? false)
    readonly property bool _nextPressed: root.connected && (root._nextRow?.isPressed ?? false)

    // Rows dim as one unit; embedded controls must not add their own opacity dimming.
    opacity: root.enabled ? 1.0 : Theming.opacityDisabled
    topLeftRadius: (root.isPressed || root._prevPressed) ? root.pressRadius : (root.connected ? (root.first ? root.effectiveRadius : Theming.radiusSm) : root.standaloneRadius)
    topRightRadius: (root.isPressed || root._prevPressed) ? root.pressRadius : (root.connected ? (root.first ? root.effectiveRadius : Theming.radiusSm) : root.standaloneRadius)
    bottomLeftRadius: (root.isPressed || root._nextPressed) ? root.pressRadius : (root.connected ? (root.last ? root.effectiveRadius : Theming.radiusSm) : root.standaloneRadius)
    bottomRightRadius: (root.isPressed || root._nextPressed) ? root.pressRadius : (root.connected ? (root.last ? root.effectiveRadius : Theming.radiusSm) : root.standaloneRadius)
    color: root.effTone ? root.effTone.row : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

    onVisibleChanged: ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    onConnectedChanged: ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    onFirstChanged: ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    onLastChanged: ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    onParentChanged: {
        if (_trackedParent && _trackedParent !== root.parent)
            ConnectedRowLayout.schedule(_trackedParent, Qt.callLater)
        _trackedParent = root.parent
        ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    }

    Component.onCompleted: {
        _trackedParent = root.parent
        ConnectedRowLayout.schedule(root.parent, Qt.callLater)
    }

    Component.onDestruction: {
        if (_trackedParent)
            ConnectedRowLayout.schedule(_trackedParent, Qt.callLater)
    }

    Connections {
        function onChildrenChanged() {
            ConnectedRowLayout.schedule(root.parent, Qt.callLater)
        }

        target: root.parent
    }

    Behavior on topLeftRadius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on topRightRadius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomLeftRadius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomRightRadius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }
}

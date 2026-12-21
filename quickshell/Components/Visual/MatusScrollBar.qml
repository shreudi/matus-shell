pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Core
import qs.Components.Animations

// M3-style scrollbar with disconnected capsule tracks and active-scroll fade.
ScrollBar {
    id: root

    required property Flickable flickable

    property var tone: null
    property color handleColor: root.effTone ? root.effTone.acc : Theming.primary
    property color trackColor: Theming.withAlpha(handleColor, 0.2)
    property real thickness: Theming.spacingSm
    property real gapSize: 4 * Theming.spacingMultiplier
    property bool showTrack: true

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    property bool _scrollActive: false
    readonly property real _visualOpacity: {
        if (root.flickable.contentHeight <= root.flickable.height && root.flickable.contentWidth <= root.flickable.width)
            return 0
        if (root.pressed || root.hovered)
            return 1.0
        if (root._scrollActive)
            return Theming.opacitySecondary
        return 0
    }

    policy: ScrollBar.AsNeeded
    implicitWidth: thickness
    implicitHeight: thickness
    visible: flickable.contentHeight > flickable.height || flickable.contentWidth > flickable.width
    padding: 0
    opacity: root._visualOpacity
    onHoveredChanged: {
        if (hovered)
            _scrollActive = true
        else
            _scrollActive = flickable.moving
    }

    // Disconnected inactive track capsules
    background: Item {
        id: backgroundItem

        readonly property real thumbStart: root.position * (root.orientation === Qt.Vertical ? height : width)
        readonly property real thumbEnd: thumbStart + root.size * (root.orientation === Qt.Vertical ? height : width)
        readonly property real gap: root.gapSize

        implicitWidth: root.thickness
        implicitHeight: root.thickness
        x: root.leftPadding
        y: root.topPadding
        width: root.availableWidth
        height: root.availableHeight

        // Before-thumb track capsule
        Rectangle {
            anchors.horizontalCenter: root.orientation === Qt.Vertical ? parent.horizontalCenter : undefined
            anchors.verticalCenter: root.orientation === Qt.Horizontal ? parent.verticalCenter : undefined
            width: root.orientation === Qt.Vertical ? root.thickness : Math.max(0, backgroundItem.thumbStart - backgroundItem.gap)
            height: root.orientation === Qt.Vertical ? Math.max(0, backgroundItem.thumbStart - backgroundItem.gap) : root.thickness
            radius: root.thickness / 2
            color: root.trackColor
            visible: root.showTrack && (root.orientation === Qt.Vertical ? height > 0 : width > 0)
        }

        // After-thumb track capsule
        Rectangle {
            anchors.horizontalCenter: root.orientation === Qt.Vertical ? parent.horizontalCenter : undefined
            anchors.verticalCenter: root.orientation === Qt.Horizontal ? parent.verticalCenter : undefined
            x: root.orientation === Qt.Horizontal ? (backgroundItem.thumbEnd + backgroundItem.gap) : 0
            y: root.orientation === Qt.Vertical ? (backgroundItem.thumbEnd + backgroundItem.gap) : 0
            width: root.orientation === Qt.Vertical ? root.thickness : Math.max(0, parent.width - x)
            height: root.orientation === Qt.Vertical ? Math.max(0, parent.height - y) : root.thickness
            radius: root.thickness / 2
            color: root.trackColor
            visible: root.showTrack && (root.orientation === Qt.Vertical ? height > 0 : width > 0)
        }
    }

    // Active thumb capsule
    contentItem: Item {
        implicitWidth: root.thickness
        implicitHeight: root.thickness

        Rectangle {
            anchors.centerIn: parent
            width: root.orientation === Qt.Vertical ? root.thickness : parent.width
            height: root.orientation === Qt.Vertical ? parent.height : root.thickness
            radius: root.thickness / 2
            color: root.handleColor
        }
    }

    Connections {
        function onMovingChanged() {
            if (root.flickable.moving) {
                hideTimer.stop()
                root._scrollActive = true
            } else {
                hideTimer.restart()
            }
        }

        target: root.flickable
    }

    Timer {
        id: hideTimer

        interval: MatusMotion.durationLong4
        onTriggered: root._scrollActive = root.flickable.moving
    }

    Behavior on opacity {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }
}

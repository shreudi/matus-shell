import QtQuick
import qs.Core

// Material Design 3 determinate linear progress bar with gap and stop indicator
Item {
    id: root

    property real progress: 0.0
    property color progressColor: Theming.primary
    property color trackColor: Theming.secondaryContainer
    property real thickness: Theming.spacingSm
    property bool showStopIndicator: true
    property real gapSize: 4
    property real dotSize: thickness
    property bool animate: true
    property int animationDuration: 100

    property real _animatedProgress: progress
    readonly property real _activeWidth: width * _animatedProgress
    readonly property bool _dotVisible: showStopIndicator && (width - _activeWidth >= dotSize + gapSize)
    readonly property real _trackX: _activeWidth > 0 ? (_activeWidth + gapSize) : 0
    readonly property real _trackWidth: Math.max(0, (showStopIndicator && _dotVisible ? (width - dotSize - gapSize) : width) - _trackX)

    implicitHeight: thickness
    implicitWidth: 200

    Behavior on _animatedProgress {
        enabled: root.animate

        NumberAnimation {
            duration: root.animationDuration
            easing.type: Easing.Linear
        }
    }

    // Active progress capsule
    Rectangle {
        x: 0
        y: (root.height - root.thickness) / 2
        width: root._activeWidth
        height: root.thickness
        radius: height / 2
        color: root.progressColor
        visible: width > 0
    }

    // Remaining track capsule
    Rectangle {
        x: root._trackX
        y: (root.height - root.thickness) / 2
        width: root._trackWidth
        height: root.thickness
        radius: height / 2
        color: root.trackColor
        visible: width > 0
    }

    // Stop indicator dot
    Rectangle {
        x: root.width - root.dotSize
        y: (root.height - root.dotSize) / 2
        width: root.dotSize
        height: root.dotSize
        radius: height / 2
        color: root.progressColor
        visible: root._dotVisible
    }
}

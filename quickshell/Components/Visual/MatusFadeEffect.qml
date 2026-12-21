pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Components.Animations

// Edge-fade layer.effect mask for Flickable-derived views
MultiEffect {
    id: root

    required property var view

    property real fadeAmount: 0.15
    property int orientation: Qt.Vertical
    property bool fadeTop: true
    property bool fadeBottom: true
    property bool fadeLeft: true
    property bool fadeRight: true

    readonly property bool _isHoriz: orientation === Qt.Horizontal
    // Non-readonly so Behavior can animate between binding updates
    property real _startFadeOpacity: (root.view && root.view.fadeEnabled === false) ? 1.0 : ((_isHoriz ? fadeLeft && view.visibleArea.xPosition > 0.0 : fadeTop && view.visibleArea.yPosition > 0.0) ? 0.0 : 1.0)
    property real _endFadeOpacity: (root.view && root.view.fadeEnabled === false) ? 1.0 : ((_isHoriz ? fadeRight && (view.visibleArea.xPosition + view.visibleArea.widthRatio) < 0.999 : fadeBottom && (view.visibleArea.yPosition + view.visibleArea.heightRatio) < 0.999) ? 0.0 : 1.0)

    maskEnabled: true
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1.0

    maskSource: mask

    Rectangle {
        id: mask

        anchors.fill: parent
        visible: false
        layer.enabled: Boolean(root.view && root.view.visible && root.view.layer.enabled)
        gradient: Gradient {
            orientation: root._isHoriz ? Gradient.Horizontal : Gradient.Vertical

            GradientStop {
                position: 0.0
                color: Qt.rgba(0.0, 0.0, 0.0, root._startFadeOpacity)
            }

            GradientStop {
                position: root.fadeAmount
                color: Qt.rgba(0.0, 0.0, 0.0, 1.0)
            }

            GradientStop {
                position: 1.0 - root.fadeAmount
                color: Qt.rgba(0.0, 0.0, 0.0, 1.0)
            }

            GradientStop {
                position: 1.0
                color: Qt.rgba(0.0, 0.0, 0.0, root._endFadeOpacity)
            }
        }
    }

    Behavior on _startFadeOpacity {
        enabled: Boolean(root.view && root.view.fadeEnabled !== false)

        MatusAnim {
            type: MatusAnim.SlowEffects
        }
    }

    Behavior on _endFadeOpacity {
        enabled: Boolean(root.view && root.view.fadeEnabled !== false)

        MatusAnim {
            type: MatusAnim.SlowEffects
        }
    }
}

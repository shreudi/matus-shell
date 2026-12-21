import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: root

    property bool checked: false
    property var tone: null
    property bool soundEnabled: true
    property real _progress: checked ? 1 : 0

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property alias pressed: ma.containsPress

    readonly property real _leftMargin: Math.round(8 * Theming.paddingMultiplier)
    readonly property real _rightMargin: Math.round(4 * Theming.paddingMultiplier)
    readonly property real _minX: _leftMargin
    readonly property real _maxX: root.width - thumb.checkedSize - _rightMargin

    signal toggled

    width: Theming.toggleWidth
    height: Theming.toggleHeight
    radius: height / 2
    clip: true
    color: root.checked ? (root.effTone ? root.effTone.acc : Theming.primary) : Theming.withAlpha(Theming.outlineVariant, 0.5)
    border.width: root.checked ? 0 : Theming.toggleOutlineWidth
    border.color: Theming.withAlpha(Theming.outline, 0.5)

    Rectangle {
        id: thumb

        readonly property real uncheckedSize: Math.round(14 * Theming.paddingMultiplier)
        readonly property real checkedSize: Math.round(24 * Theming.paddingMultiplier)
        readonly property real currentSize: uncheckedSize + (checkedSize - uncheckedSize) * Math.min(1, Math.max(0, root._progress))
        readonly property string _icon: {
            if (root.checked && root._progress >= 0.85)
                return "check"

            if (root._progress > 0.1 && root._progress < 0.85)
                return "check_indeterminate_small"

            return ""
        }
        readonly property real _iconOpacity: Math.min(1, Math.max(0, (root._progress - 0.3) / 0.7))

        width: currentSize
        height: currentSize
        radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root._minX + (root._maxX - root._minX) * root._progress
        color: root.checked ? (root.effTone ? root.effTone.accOn : Theming.primaryOn) : Theming.withAlpha(Theming.surfaceOn, 0.5)

        MatusIcon {
            anchors.centerIn: parent
            text: parent._icon
            font.pixelSize: Math.round(parent.currentSize * 0.65)
            color: root.effTone ? root.effTone.acc : Theming.primary
            opacity: parent._iconOpacity
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.soundEnabled)
                MatusSoundService.playUi(root.checked ? "ui-toggle-off" : "ui-toggle-on")
            root.toggled()
        }
    }

    // Track recolor (FastEffects: colors never overshoot).
    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on border.width {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    // FastSpatial: the thumb slides across with the M3 expressive spring curve
    Behavior on _progress {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }
}

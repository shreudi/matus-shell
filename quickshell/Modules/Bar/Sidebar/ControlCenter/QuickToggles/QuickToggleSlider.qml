pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Sliders
import qs.Components.Visual

// Fader slider tile wrapping MatusSlider with inset icon, reveal delay, and right-click menu.
Item {
    id: root

    property string trackIcon: "volume_up"
    property alias materialSymbol: root.trackIcon
    property int value: 0
    property alias sliderValue: root.value
    property int minValue: 0
    property int maxValue: 100
    property real stepSize: 1
    property bool sliderEnabled: true
    property bool active: root.value > root.minValue
    property bool revealActive: false
    property int revealDelay: 90
    property bool effectiveRevealActive: false
    property bool editMode: false
    property bool showValueIndicator: true
    property alias showValue: root.showValueIndicator
    property string unit: ""
    property int effectiveSizeW: 4
    property int effectiveSizeH: 1
    property bool nudgeOnHover: true
    property real hoverScale: 1.010
    property real pressScale: 0.98
    property real nudgeY: Math.round(-1 * Theming.paddingMultiplier)
    property bool isTopRow: false

    // 0/1-column wide and multiple cells tall renders as a vertical pill fader.
    readonly property bool vertical: root.effectiveSizeW <= 1 && root.effectiveSizeH > 1
    readonly property bool isHovered: (menuArea.containsMouse || slider.hovered) && !slider.pressed && root.enabled && root.sliderEnabled && !root.editMode
    readonly property bool isPressed: slider.pressed && root.enabled && root.sliderEnabled && !root.editMode
    readonly property bool isIndicatorVisible: slider.isIndicatorVisible

    signal moved(real value)
    signal iconClicked
    signal openMenu

    function updateRevealState() {
        if (!root.revealActive) {
            revealTimer.stop()
            root.effectiveRevealActive = false
            return
        }
        if (root.revealDelay > 0)
            revealTimer.restart()
        else
            root.effectiveRevealActive = true
    }

    anchors.fill: parent
    z: (root.isHovered || root.isPressed) ? 2 : 0
    opacity: root.enabled && root.sliderEnabled ? 1 : Theming.opacityDisabled

    onRevealActiveChanged: root.updateRevealState()

    Component.onCompleted: {
        if (root.revealActive)
            root.updateRevealState()
    }

    Timer {
        id: revealTimer

        interval: MatusMotion.scaledMs(root.revealDelay)
        repeat: false
        onTriggered: {
            if (root.revealActive)
                root.effectiveRevealActive = true
        }
    }

    // Pressable & hoverable content container
    Item {
        id: contentContainer

        anchors.fill: parent
        scale: (root.nudgeOnHover && root.enabled && root.sliderEnabled && !root.editMode) ? (root.isPressed ? root.pressScale : (root.isHovered ? root.hoverScale : 1.0)) : 1.0
        transformOrigin: Item.Center

        transform: Translate {
            y: (root.nudgeOnHover && root.enabled && root.sliderEnabled && !root.editMode) ? (root.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (root.isHovered ? root.nudgeY : 0)) : 0

            Behavior on y {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        MatusSlider {
            id: slider

            // Vertical mode rotates the horizontal control -90°, so frame dimensions are swapped.
            isVertical: root.vertical
            width: root.vertical ? root.height : root.width
            height: root.vertical ? root.width : root.height
            x: root.vertical ? Math.round((root.width - width) / 2) : 0
            y: root.vertical ? Math.round((root.height - height) / 2) : 0
            variant: MatusSlider.Variant.M
            revealActive: root.effectiveRevealActive
            from: root.minValue
            to: root.maxValue
            stepSize: root.stepSize
            showValueIndicator: root.showValueIndicator
            unit: root.unit
            flipIndicator: root.isTopRow
            enabled: root.sliderEnabled && root.enabled && !root.editMode
            active: root.active
            icon: root.trackIcon
            iconMode: MatusSlider.IconMode.Inset
            iconClickable: !root.editMode

            onMoved: root.moved(slider.value)
            onIconClicked: root.iconClicked()
        }

        // Edit mode border outline
        Rectangle {
            anchors.fill: parent
            radius: Math.min(width, height) / 2
            color: "transparent"
            border.width: 1
            border.color: Theming.withAlpha(Theming.surfaceVariantOn, root.editMode ? 0.35 : 0.0)

            Behavior on border.color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Re-assert external value while not dragging (Gotchas / CC SliderRow pattern)
        Binding {
            target: slider
            property: "value"
            value: root.value
            when: !slider.pressed
            delayed: true
        }

        // Right-click menu trigger (e.g. audio device selection)
        MouseArea {
            id: menuArea

            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            enabled: !root.editMode
            hoverEnabled: true
            onClicked: root.openMenu()
        }
    }
}

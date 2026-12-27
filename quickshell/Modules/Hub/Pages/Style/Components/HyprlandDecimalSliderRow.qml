pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Sliders
import qs.Components.Visual

// Connected slider row supporting decimal ranges and per-field reset state.
MatusConnectedRect {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property real value: 0
    property real minValue: 0
    property real maxValue: 1
    property real stepSize: 0.05
    property int decimals: 2
    property string unit: ""
    property bool active: true
    property bool revealActive: true
    property bool isOverridden: false
    property bool updateOnRelease: true
    property int sliderVariant: MatusSlider.Variant.S

    readonly property real _verticalInset: Math.round(6 * Theming.paddingMultiplier)
    readonly property real _bottomInset: Math.round(10 * Theming.paddingMultiplier)

    signal sliderValueChanged(real newValue)
    signal resetClicked

    function _formatVal(v: real): string {
        const num = root.decimals <= 0 ? String(Math.round(v)) : Number(v).toFixed(root.decimals)
        return num + root.unit
    }

    function _roundVal(v: real): real {
        if (root.decimals <= 0)
            return Math.round(v)
        const factor = Math.pow(10, root.decimals)
        return Math.round(v * factor) / factor
    }

    implicitWidth: parent ? parent.width : 0
    height: layoutCol.implicitHeight + root._verticalInset + root._bottomInset
    implicitHeight: height
    opacity: root.enabled ? 1 : Theming.opacityDisabled
    z: slider.pressed ? 2 : 0

    Column {
        id: layoutCol

        y: root._verticalInset
        width: parent.width
        spacing: Math.round(6 * Theming.spacingMultiplier)

        Item {
            width: parent.width
            height: Math.max(Theming.iconCircleSize, rowLayout.implicitHeight)
            implicitHeight: height

            MatusRowLayout {
                id: rowLayout

                anchors.fill: parent
                tone: root.effTone
                title: root.title
                subtitle: root.subtitle
                iconName: root.iconName
                active: root.active
                showIcon: root.iconName !== ""
                rightChildren: [
                    MatusResetButton {
                        tone: root.effTone
                        isModified: root.isOverridden
                        onClicked: root.resetClicked()
                        visible: true
                        opacity: root.isOverridden ? (hovered ? 1 : Theming.opacityHint) : 0
                        enabled: root.isOverridden && root.enabled
                    },
                    MatusChip {
                        tone: root.effTone
                        clickable: false
                        size: MatusChip.Size.S
                        customColor: root.effTone ? root.effTone.bg : Theming.primaryContainer
                        customTextColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                        text: root._formatVal(slider.value)
                        textAlignment: Text.AlignHCenter
                    }
                ]
            }
        }

        MatusSlider {
            id: slider

            x: Theming.spacingLg
            width: parent.width - (Theming.spacingLg * 2)
            tone: root.effTone
            variant: root.sliderVariant
            revealActive: root.revealActive
            from: root.minValue
            to: root.maxValue
            stepSize: root.stepSize
            enabled: root.enabled
            active: root.active
            onMoved: {
                if (!root.updateOnRelease)
                    root.sliderValueChanged(root._roundVal(slider.value))
            }
            onPressedChanged: {
                if (!slider.pressed && root.updateOnRelease)
                    root.sliderValueChanged(root._roundVal(slider.value))
            }

            Binding {
                target: slider
                property: "value"
                value: root.value
                when: !slider.pressed
                delayed: true
            }
        }
    }
}

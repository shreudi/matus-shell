import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Sliders
import qs.Components.Visual

// Hub settings row with a full-width slider below its title and value controls.
MatusConnectedRect {
    id: root

    enum Mode {
        Title,
        TitleSubtitle
    }

    property string title: ""
    property string subtitle: ""
    property int mode: MatusSliderRow.Mode.TitleSubtitle
    property string iconName: ""
    property int value: 0
    property int minValue: 0
    property int maxValue: 100
    property real stepSize: 1
    property bool active: true
    property bool revealActive: true
    property string unit: ""
    property var defaultValue: undefined
    // Opt-in config path for direct value commit and reset.
    property string configKey: ""
    property int sliderVariant: MatusSlider.Variant.S
    property bool updateOnRelease: false
    property bool soundEnabled: true
    readonly property bool _hasTitle: root.title !== ""
    readonly property bool _hasSubtitle: root.mode === MatusSliderRow.Mode.TitleSubtitle && root.subtitle !== ""
    readonly property real _horizontalInset: Math.round(8 * Theming.paddingMultiplier)
    readonly property real _verticalInset: Math.round(6 * Theming.paddingMultiplier)
    readonly property real _bottomInset: Math.round(10 * Theming.paddingMultiplier)

    signal sliderValueChanged(int newValue)
    signal resetClicked

    function _commitValue(v: int) {
        if (root.configKey)
            MatusConfig.commitPathValue(root.configKey, v)
        root.sliderValueChanged(v)
    }

    function _resetToDefault() {
        if (root.configKey && root.defaultValue !== undefined)
            MatusConfig.commitPathValue(root.configKey, root.defaultValue, true)
        root.resetClicked()
    }

    // Live width hint for ColumnLayout parents.
    implicitWidth: parent ? parent.width : 0
    height: layoutColumn.implicitHeight + root._verticalInset + root._bottomInset
    implicitHeight: height
    opacity: root.enabled ? 1 : Theming.opacityDisabled
    z: slider.pressed ? 2 : 0

    Column {
        id: layoutColumn

        x: root._horizontalInset
        y: root._verticalInset
        width: parent.width - (root._horizontalInset * 2)
        spacing: Math.round(6 * Theming.spacingMultiplier)

        // Header row with the title, value chip, and reset control.
        Item {
            id: headerItem

            width: parent.width
            height: Math.max(Theming.iconCircleSize, rowLayout.implicitHeight)
            implicitHeight: height

            MatusRowLayout {
                id: rowLayout

                anchors.fill: parent
                anchors.leftMargin: Math.round(8 * Theming.paddingMultiplier)
                anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
                tone: root.effTone
                title: root._hasTitle ? root.title : ""
                subtitle: root._hasSubtitle ? root.subtitle : ""
                iconName: root.iconName
                active: root.active
                showIcon: root.iconName !== ""
                rightChildren: [
                    MatusResetButton {
                        tone: root.effTone
                        isModified: root.defaultValue !== undefined && root.value !== root.defaultValue
                        onClicked: root._resetToDefault()

                        // Keep visible while reset exists for this row to avoid layout jump.
                        visible: root.defaultValue !== undefined
                        opacity: isModified ? (hovered ? 1 : Theming.opacityHint) : 0
                        enabled: isModified && root.enabled
                    },
                    MatusChip {
                        tone: root.effTone
                        clickable: false
                        size: MatusChip.Size.S
                        customColor: root.effTone ? root.effTone.bg : Theming.primaryContainer
                        customTextColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                        text: Math.round(slider.value) + root.unit
                        textAlignment: Text.AlignHCenter
                    }
                ]
            }
        }

        MatusSlider {
            id: slider

            x: root._horizontalInset
            width: parent.width - (root._horizontalInset * 2)
            tone: root.effTone
            variant: root.sliderVariant
            revealActive: root.revealActive
            from: root.minValue
            to: root.maxValue
            stepSize: root.stepSize
            unit: root.unit
            enabled: root.enabled
            active: root.active
            soundEnabled: root.soundEnabled
            onMoved: {
                if (!root.updateOnRelease)
                    root._commitValue(Math.round(slider.value))
            }
            onPressedChanged: {
                if (!slider.pressed && root.updateOnRelease)
                    root._commitValue(Math.round(slider.value))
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

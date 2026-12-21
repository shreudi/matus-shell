import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: card

    property bool isOpen: false
    property string label: ""
    property real value: 0
    property string iconName: "thermostat"
    property bool isWarning: false
    // Overrides the rendered text when non-empty (e.g. "--" for missing data).
    property string valueText: ""

    function resetEntrance() {
        textAnim.reset()
        labelAnim.reset()
    }

    function startEntrance() {
        textAnim.start()
        labelAnim.start()
    }

    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    radius: Theming.radiusLg

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: 0

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            Layout.leftMargin: Math.round(5 * Theming.spacingMultiplier) // manually offset to the right so they look evenly spaced
            Layout.bottomMargin: Math.round(5 * Theming.spacingMultiplier) // slightly higher so it appears more centered
            spacing: 0

            MatusText {
                id: valueText

                text: card.valueText !== "" ? card.valueText : Math.round(card.value) + "°"
                color: card.isWarning ? Theming.error : Theming.surfaceOn
                size: Theming.fontSizeDisplay
                axes: ({
                        "wght": 900,
                        "wdth": 100
                    })
                horizontalAlignment: Text.AlignRight
                Layout.alignment: Qt.AlignRight
            }

            MatusText {
                id: labelText

                text: card.label
                color: Theming.withAlpha(card.isWarning ? Theming.error : Theming.surfaceOn, 0.7)
                size: Theming.fontSizeSmaller
                axes: ({
                        "wght": 900,
                        "wdth": 100
                    })
                horizontalAlignment: Text.AlignRight
                Layout.alignment: Qt.AlignRight
            }
        }

        // Metric ring
        Item {
            Layout.preferredWidth: Math.round(65 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(65 * Theming.paddingMultiplier)
            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: Math.round(-15 * Theming.spacingMultiplier) // manually offset to the right so they look evenly spaced

            MatusCircularProgress {
                anchors.fill: parent
                value: card.value / 100
                revealActive: card.isOpen
                revealDelay: 160
                gap: Math.round(10 * Theming.paddingMultiplier)
                size: Math.round(65 * Theming.paddingMultiplier)
                thickness: Math.max(6, Math.round(4 * Theming.paddingMultiplier))
                indicatorColor: card.isWarning ? Theming.error : Theming.primary
                trackColor: Theming.withAlpha(Theming.primaryContainer, 0.75)
                showStopIndicator: true
                iconName: card.iconName
                iconColor: card.isWarning ? Theming.error : Theming.primary
            }
        }
    }

    PopAnim {
        id: textAnim

        target: valueText
        delayBase: 160
    }

    FadeAnim {
        id: labelAnim

        target: labelText
        delayBase: 200
    }
}

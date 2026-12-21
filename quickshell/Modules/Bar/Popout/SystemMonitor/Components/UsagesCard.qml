import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

Rectangle {
    id: card

    property bool isOpen: false
    property string label: ""
    property string valueText: ""
    property real fillLevel: 0
    property string iconName: ""
    property int shapePreset: MaterialShape.Shape.Gem
    property bool isWarning: false

    function resetEntrance() {
        shapeAnim.reset()
        textAnim.reset()
        labelAnim.reset()
    }

    function startEntrance() {
        shapeAnim.start()
        textAnim.start()
        labelAnim.start()
    }

    color: card.isWarning ? Theming.errorContainer : Theming.primaryContainer
    radius: Theming.radiusLg

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingMd

        Item {
            Layout.preferredWidth: Math.round(65 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(65 * Theming.paddingMultiplier)
            Layout.alignment: Qt.AlignVCenter

            LiquidShape {
                id: shape

                anchors.fill: parent
                opacity: 0.0

                transform: Translate {
                    id: shapeTranslate
                }
                fillLevel: card.fillLevel
                shape: card.shapePreset
                iconName: card.iconName
                accent: card.isWarning ? Theming.error : Theming.primary // The cookie color for icon
                accentOn: card.isWarning ? Theming.errorOn : Theming.primaryOn
                waveColor: card.isWarning ? Theming.error : Theming.primary
                backdropColor: Theming.withAlpha(Theming.surfaceContainerLowest, 0.4)
                active: card.isOpen
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            Layout.bottomMargin: Math.round(5 * Theming.spacingMultiplier) // slightly higher so it appears more centered
            spacing: 0

            MatusText {
                id: valueText

                text: card.valueText
                color: card.isWarning ? Theming.errorContainerOn : Theming.primaryContainerOn
                size: Theming.fontSizeDisplay
                axes: ({
                        "wght": 900,
                        "wdth": 100
                    })
                opacity: 0.0
                scale: 0.9
                horizontalAlignment: Text.AlignLeft
                Layout.alignment: Qt.AlignLeft
            }

            MatusText {
                id: labelText

                text: card.label
                color: Theming.withAlpha(card.isWarning ? Theming.errorContainerOn : Theming.primaryContainerOn, 0.7)
                size: Theming.fontSizeSmaller
                axes: ({
                        "wght": 900,
                        "wdth": 100
                    })
                opacity: 0.0
                horizontalAlignment: Text.AlignLeft
                Layout.alignment: Qt.AlignLeft
            }
        }
    }

    SlideAnim {
        id: shapeAnim

        target: shape
        slide: shapeTranslate
        offset: -Math.round(15 * Theming.paddingMultiplier)
        delayBase: 80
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

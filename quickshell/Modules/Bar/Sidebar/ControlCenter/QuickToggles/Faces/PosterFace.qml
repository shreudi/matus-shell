pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Poster face (2x3+) with oversized headline typography that re-deals on toggle.
Item {
    id: root

    required property var tileState

    property real baseCellHeight: 56
    property bool editMode: false

    readonly property bool isOn: Boolean(tileState.toggled)
    readonly property string heroValue: tileState.heroValue || ""
    readonly property string heroUnit: tileState.heroUnit || ""
    readonly property bool hasHero: heroValue !== ""

    readonly property real pad: root.scaled(16)
    readonly property color ink: root.isOn ? Theming.primaryOn : Theming.surfaceOn
    readonly property var lines: root.hasHero ? [root.heroValue] : (tileState.name || "").toUpperCase().split(/\s+/).filter(word => word.length > 0).slice(0, 3)
    readonly property real stageTop: posterIcon.y + posterIcon.height + root.scaled(8)
    readonly property real stageHeight: posterFooter.y - stageTop - root.scaled(6)

    readonly property var axesWide: ({
            "wght": 640,
            "wdth": 122,
            "ROND": 100
        })
    readonly property var axesPoster: ({
            "wght": 820,
            "wdth": 28,
            "ROND": 40
        })
    readonly property var axesDigitsBold: ({
            "wght": 760,
            "wdth": 40,
            "ROND": 100
        })

    signal mainToggled
    signal altActivated

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    PowerSpot {
        anchors.centerIn: posterIcon
        size: root.scaled(38)
        ink: root.ink
        editMode: root.editMode
        available: root.tileState.available !== false
        onClicked: root.mainToggled()
    }

    MatusIcon {
        id: posterIcon

        x: root.pad
        y: root.pad
        text: root.tileState.icon
        font.pixelSize: Math.round(root.scaled(22) * Theming.fontMultiplier)
        fill: root.isOn ? 1 : 0
        color: root.ink

        Behavior on fill {
            NumberAnimation {
                duration: MatusMotion.durationDefaultEffects
            }
        }
    }

    DialogArrow {
        x: root.width - width - root.pad + root.scaled(4)
        y: root.pad - root.scaled(4)
        size: root.scaled(30)
        contentColor: root.ink
        hasMenu: Boolean(root.tileState.hasMenu)
        editMode: root.editMode
        onClicked: root.altActivated()
    }

    Column {
        x: root.pad
        y: root.stageTop
        width: root.width - root.pad * 2

        Repeater {
            model: root.lines

            delegate: Item {
                id: line

                required property string modelData
                required property int index

                property real deal: 0

                width: parent.width
                height: Math.floor(root.stageHeight / root.lines.length)
                clip: true

                // On every toggle the lines re-deal from below, one after another
                Connections {
                    function onIsOnChanged() {
                        line.dealIn.restart()
                    }

                    target: root
                }

                SequentialAnimation {
                    id: dealIn

                    PropertyAction {
                        target: line
                        property: "deal"
                        value: 1
                    }

                    PauseAnimation {
                        duration: MatusMotion.scaledMs(60) * line.index
                    }

                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                        target: line
                        property: "deal"
                        to: 0
                    }
                }

                TextMetrics {
                    id: lineMetrics

                    font.family: Theming.fontFamily
                    font.pixelSize: 100
                    font.variableAxes: root.hasHero ? root.axesDigitsBold : root.axesPoster
                    text: line.modelData
                }

                MatusText {
                    readonly property real inkW: lineMetrics.tightBoundingRect.width / 100
                    readonly property real inkH: lineMetrics.tightBoundingRect.height / 100

                    x: -lineMetrics.tightBoundingRect.x / 100 * font.pixelSize
                    anchors.baseline: parent.bottom
                    transform: Translate {
                        y: line.deal * line.height * 0.6
                    }

                    opacity: 1 - line.deal * 0.8
                    text: line.modelData
                    size: inkW > 0 && inkH > 0 ? Math.max(10, Math.floor(Math.min(line.width / inkW, (line.height - root.scaled(4)) / inkH))) : 10
                    axes: root.hasHero ? root.axesDigitsBold : root.axesPoster
                    color: root.ink

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }
        }
    }

    Column {
        id: posterFooter

        x: root.pad
        width: root.width - root.pad * 2
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.pad

        MatusText {
            width: parent.width
            visible: root.hasHero
            text: root.tileState.name + (root.heroUnit !== "" ? " (" + root.heroUnit + ")" : "")
            elide: Text.ElideRight
            size: Math.round(root.scaled(14) * Theming.fontMultiplier)
            axes: root.axesWide
            color: root.ink
        }

        MatusText {
            width: parent.width
            visible: text !== ""
            text: root.tileState.statusText || ""
            elide: Text.ElideRight
            size: Math.round(root.scaled(12) * Theming.fontMultiplier)
            color: root.ink
            opacity: 0.72
        }
    }
}

pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Spine face (1x3+) with vertical slanted condensed title along the column.
Item {
    id: root

    required property var tileState

    property real baseCellHeight: 56
    property bool editMode: false

    readonly property bool isOn: Boolean(tileState.toggled)
    readonly property bool isInput: Boolean(tileState && (tileState.endpointType === "mic" || tileState.id === "mic"))
    readonly property color colAccent: isInput ? Theming.tertiary : ((tileState && tileState.accentColor) ? tileState.accentColor : Theming.primary)
    readonly property color colAccentOn: isInput ? Theming.tertiaryOn : Theming.primaryOn
    readonly property color colAccentContainer: isInput ? Theming.tertiaryContainer : Theming.primaryContainer
    readonly property color colOnAccentContainer: isInput ? Theming.tertiaryContainerOn : Theming.primaryContainerOn

    readonly property real pad: root.scaled(10)
    readonly property var words: (tileState.name || "").split(/\s+/).filter(word => word.length > 0)
    readonly property int split: Math.ceil(words.length / 2)
    readonly property string lineA: words.length > 1 ? words.slice(0, split).join(" ") : (tileState.name || "")
    readonly property string lineB: words.length > 1 ? words.slice(split).join(" ") : ""
    readonly property int lines: lineB === "" ? 1 : 2
    readonly property real bottomPad: root.scaled(root.lines > 1 ? 24 : 14)
    readonly property real run: root.height - badge.y - badge.height - pad - bottomPad
    readonly property real across: root.width - pad * 2

    readonly property var axesSpine: ({
            "wght": 680,
            "wdth": 62,
            "ROND": 0,
            "slnt": -10
        })

    signal mainToggled
    signal altActivated

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    Rectangle {
        id: badge

        width: root.width - root.pad * 2
        height: width
        x: root.pad
        y: root.pad
        radius: width / 2
        color: root.isOn ? root.colAccent : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        PowerSpot {
            anchors.fill: parent
            size: parent.width
            ink: root.isOn ? root.colAccentOn : Theming.surfaceVariantOn
            editMode: root.editMode
            available: root.tileState.available !== false
            onClicked: root.mainToggled()
        }

        MatusIcon {
            anchors.centerIn: parent
            text: root.tileState.icon
            font.pixelSize: Math.round(root.scaled(26) * Theming.fontMultiplier)
            fill: root.isOn ? 1 : 0
            color: root.isOn ? root.colAccentOn : Theming.surfaceVariantOn

            Behavior on fill {
                NumberAnimation {
                    duration: MatusMotion.durationDefaultEffects
                }
            }
        }
    }

    TextMetrics {
        id: spineMetricsA

        font.family: Theming.fontFamily
        font.pixelSize: 100
        font.variableAxes: root.axesSpine
        text: root.lineA
    }

    TextMetrics {
        id: spineMetricsB

        font.family: Theming.fontFamily
        font.pixelSize: 100
        font.variableAxes: root.axesSpine
        text: root.lineB
    }

    // Read bottom to top; two rotated lines when the name has two words or more
    MatusText {
        readonly property real longest: Math.max(spineMetricsA.advanceWidth, root.lines > 1 ? spineMetricsB.advanceWidth : 0) / 100

        width: root.run
        rotation: -90
        transformOrigin: Item.Center
        x: (root.width - width) / 2
        y: badge.y + badge.height + root.pad + (root.run - height) / 2
        text: root.lines > 1 ? root.lineA + "\n" + root.lineB : root.lineA
        clip: true
        lineHeight: 0.86
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        size: longest > 0 ? Math.max(10, Math.floor(Math.min(root.run / longest, root.across * 0.8 / (root.lines * 0.86)))) : 10
        axes: root.axesSpine
        color: root.isOn ? root.colOnAccentContainer : Theming.transparentize(Theming.surfaceOn, 0.35)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }
}

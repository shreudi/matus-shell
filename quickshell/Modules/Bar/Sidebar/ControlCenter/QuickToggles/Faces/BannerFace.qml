pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Banner face (2x1) with variable-weight status text and scalloped level fill.
Item {
    id: root

    required property var tileState

    property real baseCellHeight: 56
    property real buttonRadius: Theming.radiusLg
    property bool editMode: false

    readonly property bool isOn: Boolean(tileState.toggled)
    readonly property string heroValue: tileState.heroValue || ""
    readonly property string heroUnit: tileState.heroUnit || ""
    readonly property real heroLevel: tileState.heroLevel !== undefined ? Number(tileState.heroLevel) : -1
    readonly property bool hasHero: heroValue !== ""

    readonly property real pad: root.scaled(16)
    readonly property color ink: root.isOn ? Theming.primaryContainerOn : Theming.surfaceOn
    readonly property bool hasLevel: root.heroLevel >= 0
    readonly property real level: Math.max(0, Math.min(1, root.heroLevel))

    // Statusless toggles center the icon + caption pair instead of docking left beside empty line
    readonly property bool compact: !root.hasHero && (!tileState.statusText || tileState.statusText === "")

    property real boldness: root.isOn ? 1 : 0

    readonly property var axesCaption: ({
            "wght": 700,
            "wdth": 100,
            "ROND": 100
        })

    signal mainToggled
    signal altActivated

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    function blend(low, high, progress) {
        return Math.round(low + (high - low) * progress)
    }

    Behavior on boldness {
        MatusAnim {
            type: MatusAnim.DefaultEffects
        }
    }

    // Scalloped shape fill cut by tile outline
    ClippingRectangle {
        anchors.fill: parent
        radius: root.buttonRadius
        color: "transparent"
        opacity: root.level >= 0.995 ? 0 : 1
        visible: root.hasLevel && opacity > 0

        MaterialShape {
            readonly property real size: Math.round(Math.max(root.width * 1.25, root.height * 4))

            property real shownLevel: root.level

            width: size
            height: size
            x: root.width * shownLevel - size
            y: (root.height - size) / 2
            rotation: shownLevel * 90
            shapeString: "Cookie12Sided"
            color: Theming.transparentize(root.ink, root.isOn ? 0.84 : 0.9)

            Behavior on shownLevel {
                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    PowerSpot {
        anchors.centerIn: typeIcon
        size: root.scaled(40)
        ink: root.ink
        editMode: root.editMode
        available: root.tileState.available !== false
        onClicked: root.mainToggled()
    }

    MatusIcon {
        id: typeIcon

        x: root.compact ? Math.round((root.width - (width + root.scaled(12) + typeCol.implicitWidth)) / 2) : root.pad
        anchors.verticalCenter: parent.verticalCenter
        text: root.tileState.icon
        font.pixelSize: Math.round(root.scaled(24) * Theming.fontMultiplier)
        fill: root.isOn ? 1 : 0
        color: root.ink

        Behavior on fill {
            NumberAnimation {
                duration: MatusMotion.durationDefaultEffects
            }
        }
    }

    Column {
        id: typeCol

        x: typeIcon.x + typeIcon.width + root.scaled(12)
        width: root.compact ? implicitWidth : root.width - x - root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: -root.scaled(2)

        MatusText {
            width: root.compact ? implicitWidth : parent.width
            text: (root.tileState.name || "").toUpperCase()
            elide: Text.ElideRight
            size: Math.round(root.scaled(10) * Theming.fontMultiplier)
            font.letterSpacing: 0.8
            axes: root.axesCaption
            color: root.ink
            opacity: 0.72
        }

        MatusText {
            width: root.compact ? implicitWidth : parent.width
            text: root.hasHero ? (root.heroValue + root.heroUnit) : (root.tileState.statusText || "")
            elide: Text.ElideRight
            size: Math.round(root.scaled(16) * Theming.fontMultiplier)
            axes: ({
                    "wght": root.blend(300, 780, root.boldness),
                    "wdth": root.blend(62, 100, root.boldness),
                    "ROND": 100
                })
            color: root.ink
        }
    }
}

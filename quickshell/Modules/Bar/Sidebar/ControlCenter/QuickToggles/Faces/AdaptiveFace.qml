pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Components.Visual

// Adaptive tile face reflowing across 1x1, 1x2, 2x1, and 2x2 footprints.
Item {
    id: root

    required property var tileState

    property real morphWideProgress: 0
    property real morphTallProgress: 0
    property real resizeDirectionX: 0
    property real resizeDirectionY: 1
    property real baseCellHeight: 56
    property color colText: Theming.surfaceVariantOn
    property color colIcon: Theming.surfaceVariantOn
    property real expandedStatusTransparency: 0.3
    property bool editMode: false
    property bool isOneByOne: false

    readonly property real wide: root.morphWideProgress
    readonly property real tall: root.morphTallProgress
    readonly property real pad: root.scaled(12)

    // Vertical look: tall narrow tiles re-center icon and labels;
    // centerExpandedIcon types always center when tall instead of docking left.
    readonly property bool hasCenterExpandedIcon: Boolean(tileState && tileState.centerExpandedIcon)
    readonly property real center: hasCenterExpandedIcon ? 1 : 1 - wide
    readonly property real diameter: Resize.mix(root.baseCellHeight - root.scaled(12), root.scaled(hasCenterExpandedIcon ? Resize.mix(54, 66, wide) : Resize.mix(54, 44, wide)), tall)
    readonly property real iconX: Resize.mix(Resize.mix((width - diameter) / 2, root.scaled(6), wide), Resize.mix(root.scaled(12), (width - diameter) / 2, center), tall)
    readonly property real iconY: Resize.mix((height - diameter) / 2, hasCenterExpandedIcon ? Math.max(root.scaled(4), (height * 0.6 - diameter) / 2) : root.scaled(12), tall)
    readonly property real labelX: Resize.mix(iconX + diameter + root.scaled(10), hasCenterExpandedIcon ? root.scaled(8) : Resize.mix(root.scaled(8), root.scaled(12), wide), tall)
    readonly property real labelWidth: Math.max(0, width - labelX - pad)
    readonly property real labelY: Resize.mix((height - labels.height) / 2, height - labels.height - root.scaled(12), tall)

    // Icon circle: invisible on plain 1x1 tiles, fades in on tall tiles.
    readonly property real circleReveal: Resize.mix(tileState && tileState.toggled && tileState.hasMenu ? wide : 0, 1, tall)

    signal iconClicked

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    // Shared icon surface
    Item {
        id: iconButton

        x: root.iconX
        y: root.iconY
        width: root.diameter
        height: width

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            enabled: !root.editMode && !root.isOneByOne && root.tileState.hasMenu
            onClicked: root.iconClicked()
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: root.tileState.toggled ? Theming.primary : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
            opacity: root.circleReveal
            visible: opacity > 0.001

            Behavior on opacity {
                NumberAnimation {
                    duration: MatusMotion.durationDefaultEffects
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveDefaultEffects
                }
            }
        }

        MorphLayer {
            anchors.fill: parent
            directionX: root.resizeDirectionX
            directionY: root.resizeDirectionY
            travel: root.scaled(8)

            MatusIcon {
                anchors.centerIn: parent
                text: (root.tileState && root.tileState.icon) ? root.tileState.icon : "circle"
                fill: (root.tileState && root.tileState.toggled) ? 1 : 0
                color: root.colIcon

                font.pixelSize: Math.round(Resize.mix(Resize.mix(root.scaled(24), root.scaled(22), root.wide), root.scaled(root.hasCenterExpandedIcon ? Resize.mix(26, 28, root.wide) : Resize.mix(26, 24, root.wide)), root.tall) * Theming.fontMultiplier)

                Behavior on fill {
                    NumberAnimation {
                        duration: MatusMotion.durationDefaultEffects
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: MatusMotion.durationDefaultEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: MatusMotion.curveDefaultEffects
                    }
                }
            }
        }
    }

    // Title + status labels
    MorphLayer {
        id: labels

        x: root.labelX
        y: root.labelY
        width: root.labelWidth
        height: nameLabel.implicitHeight + statusLabel.implicitHeight
        reveal: Resize.progress(Math.max(root.wide, root.tall), 0.2, 0.85)
        directionX: root.resizeDirectionX
        directionY: root.resizeDirectionY
        travel: root.scaled(14)

        MatusText {
            id: nameLabel

            // Re-centers text on tall tiles; left-aligned otherwise.
            x: (parent.width - width) / 2 * root.tall * root.center
            width: Math.min(implicitWidth, parent.width)
            text: (root.tileState && root.tileState.name) ? root.tileState.name : ""
            size: Math.round(Resize.mix(root.scaled(11), root.scaled(13), root.tall * root.wide) * Theming.fontMultiplier)
            weight: MatusText.Weight.DemiBold
            color: root.colText
            elide: Text.ElideRight
        }

        MatusText {
            id: statusLabel

            x: (parent.width - width) / 2 * root.tall * root.center
            y: nameLabel.height
            width: Math.min(implicitWidth, parent.width)
            text: (root.tileState && root.tileState.statusText) ? root.tileState.statusText : ""
            visible: text !== ""
            size: Math.round(root.scaled(12) * Theming.fontMultiplier)
            color: Theming.transparentize(root.colText, root.expandedStatusTransparency * root.tall)
            elide: Text.ElideRight
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar

// Pill-shaped bar widget shell with GridLayout and press ripple.
Item {
    id: root

    default property alias contentData: rowLayout.data
    readonly property alias contentWidth: rowLayout.implicitWidth
    // Plain property so GridLayout column/row spacing can both follow it.
    property real spacing: Theming.spacingSm
    property alias hovered: ma.containsMouse
    property bool clickable: true
    property bool soundEnabled: true
    property int orientation: 0
    property color groupOnColor: Theming.surfaceOn

    property int padH: Math.round(10 * Theming.paddingMultiplier)
    property int padLeft: padH
    property int padRight: padH
    property int padTop: padH
    property int padBottom: padH

    // Segmented seam corners — MatusBarSection injects group radii into these
    property alias slotStartRadius: ripple.slotStartRadius
    property alias slotEndRadius: ripple.slotEndRadius

    signal clicked
    signal pressed(real mouseX, real mouseY)

    clip: true
    implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (rowLayout.implicitWidth + padLeft + padRight)
    implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (rowLayout.implicitHeight + padTop + padBottom) : Theming.barPillHeight
    width: implicitWidth
    height: implicitHeight
    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

    // Pill morph — the group chrome follows the widget
    Behavior on implicitWidth {
        MatusAnim {
            type: MatusAnim.Standard
        }
    }

    Behavior on implicitHeight {
        MatusAnim {
            type: MatusAnim.Standard
        }
    }

    // Grid transposes Row into Column when vertical so children share one layout.
    GridLayout {
        id: rowLayout

        columns: root.orientation === BarGeometry.Orientation.Vertical ? 1 : -1
        rows: root.orientation === BarGeometry.Orientation.Vertical ? -1 : 1
        x: root.orientation === BarGeometry.Orientation.Vertical ? ((parent.width - width) / 2) : root.padLeft
        y: root.orientation === BarGeometry.Orientation.Vertical ? root.padTop : ((parent.height - height) / 2)
        columnSpacing: root.spacing
        rowSpacing: root.spacing
        z: 1
    }

    MatusSlotRipple {
        id: ripple

        anchors.fill: parent
        vertical: root.orientation === BarGeometry.Orientation.Vertical
        slotStartRadius: Theming.radiusPill
        slotEndRadius: Theming.radiusPill
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: function (mouse) {
            if (root.clickable) {
                ripple.triggerRipple(mouse.x, mouse.y)
                root.pressed(mouse.x, mouse.y)
            } else {
                mouse.accepted = false
            }
        }
        onClicked: {
            if (root.clickable) {
                if (root.soundEnabled)
                    MatusSoundService.playUi("ui-click")
                root.clicked()
            }
        }
    }
}

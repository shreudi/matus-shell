import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Visual

MatusConnectedRect {
    id: root

    property alias title: rowLayout.title
    property alias subtitle: rowLayout.subtitle
    property alias iconName: rowLayout.iconName
    property alias iconActiveName: rowLayout.iconActiveName
    property alias active: rowLayout.active
    property alias showIconCircle: rowLayout.showIconCircle
    property bool interactive: true
    property bool soundEnabled: true
    property string clickSound: "ui-click"
    property bool nudgeOnHover: true
    property real hoverScale: 1.01
    property real pressScale: 0.96

    default property alias middleChildren: rowLayout.middleChildren
    property alias rightChildren: rowLayout.rightChildren

    readonly property bool _rowPressed: ma.containsPress

    signal clicked

    // Implicit mirrors keep ColumnLayout instances sized from live bindings.
    width: parent ? parent.width : 200
    implicitWidth: parent ? parent.width : 200
    implicitHeight: rowLayout.stackRight ? rowLayout.stackedHeight : ((subtitle !== "" && !rowLayout._compact) ? Theming.rowHeightTall : Theming.rowHeight)

    isPressed: root.interactive && root.enabled && root._rowPressed
    scale: (root.nudgeOnHover && root.interactive && root.enabled) ? (root.isPressed ? root.pressScale : (ma.containsMouse ? root.hoverScale : 1.0)) : 1.0
    z: (root.interactive && root.enabled && (ma.containsMouse || root.isPressed)) ? 1 : 0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    MatusRowLayout {
        id: rowLayout

        tone: root.effTone
        anchors.fill: parent
        z: 1
    }

    // Hover background overlay
    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: Theming.withAlpha(root.effTone ? root.effTone.on : Theming.surfaceOn, Theming.opacityHover)
        visible: root.interactive && ma.containsMouse

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Click ripple
    MatusRipple {
        id: ripple

        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        clip: true
        enabled: root.interactive
        rippleColor: root.effTone ? root.effTone.acc : Theming.primary
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        visible: root.interactive
        hoverEnabled: root.interactive
        cursorShape: (root.interactive && root.enabled) ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.interactive && root.enabled
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: {
            if (root.soundEnabled)
                MatusSoundService.playUi(root.clickSound)
            root.clicked()
        }
    }
}

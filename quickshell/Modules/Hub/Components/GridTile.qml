pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Clickable swatch tile chrome shared by Style page pickers & HubOptionGrid.
Rectangle {
    id: tile

    property bool active: false
    property bool clickEnabled: true
    property bool soundEnabled: true
    property var customColor: undefined
    property var customActiveColor: undefined
    property var tone: null
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)
    readonly property alias hovered: ma.containsMouse
    default property alias content: contentHost.data

    readonly property var effTone: tile.tone ?? QsWindow.window?.currentTone ?? null
    readonly property var _hubTone: effTone
    readonly property real pressedRadius: Math.round(8 * Theming.radiusMultiplier)
    readonly property real stateOpacity: !enabled ? 0 : ma.containsPress ? Theming.opacityPress : ma.containsMouse ? Theming.opacityHover : 0

    signal clicked

    radius: ma.containsPress ? tile.pressedRadius : Theming.radiusLg
    color: tile.active ? (customActiveColor !== undefined ? customActiveColor : (tile.effTone ? tile.effTone.acc : Theming.primary)) : (customColor !== undefined ? customColor : (tile.effTone ? tile.effTone.well : Theming.surfaceContainerHigh))
    scale: (tile.nudgeOnHover && tile.enabled && tile.clickEnabled) ? (ma.containsPress ? tile.pressScale : (ma.containsMouse ? tile.hoverScale : 1.0)) : 1.0
    transformOrigin: Item.Center
    z: (tile.enabled && ma.containsMouse) ? 1 : 0

    transform: Translate {
        y: (tile.nudgeOnHover && tile.enabled && tile.clickEnabled) ? (ma.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (ma.containsMouse ? tile.nudgeY : 0)) : 0

        Behavior on y {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }

    Behavior on radius {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover/press state scrim over the tile color
    Rectangle {
        anchors.fill: parent
        radius: tile.radius
        color: {
            var baseColor = tile.effTone ? (tile.active ? tile.effTone.accOn : tile.effTone.acc) : (tile.active ? Theming.primaryOn : Theming.primary)
            return Theming.withAlpha(baseColor, tile.stateOpacity)
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: ripple

        anchors.fill: parent
        cornerRadius: tile.radius
        rippleColor: tile.effTone ? (tile.active ? tile.effTone.accOn : tile.effTone.acc) : (tile.active ? Theming.primaryOn : Theming.primary)
    }

    // Consumer content, laid out by the consumer itself — above the scrim,
    // below the click handling.
    Item {
        id: contentHost

        anchors.fill: parent
    }

    MouseArea {
        id: ma

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: tile.clickEnabled
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: {
            if (tile.soundEnabled)
                MatusSoundService.playUi("ui-click")
            tile.clicked()
        }
    }
}

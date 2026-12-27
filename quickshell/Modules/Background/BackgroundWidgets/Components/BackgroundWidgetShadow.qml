pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core

// Zero-FBO analytical drop shadow for rectangular and circular background widgets
RectangularShadow {
    property bool active: true

    anchors.fill: parent
    z: -1
    visible: MatusConfig.backgroundWidgets.showShadows && active
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    blur: 36
    spread: -4
    offset.x: 0
    offset.y: 10
    color: Theming.withAlpha(Theming.shadow, 0.5)
}

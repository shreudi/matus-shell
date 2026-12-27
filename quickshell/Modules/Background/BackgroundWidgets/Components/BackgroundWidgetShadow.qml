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
    blur: MatusWidgetRegistry.widgetShadowBlur
    spread: MatusWidgetRegistry.widgetShadowSpread
    offset.x: 0
    offset.y: MatusWidgetRegistry.widgetShadowOffsetY
    color: Theming.withAlpha(Theming.shadow, MatusWidgetRegistry.widgetShadowOpacity)
}

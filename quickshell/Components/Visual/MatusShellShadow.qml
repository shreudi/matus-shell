import QtQuick
import QtQuick.Effects
import qs.Core

// Zero-FBO analytical drop shadow matching shellShadow* tokens for floating shell surfaces.
RectangularShadow {
    property bool active: true

    anchors.fill: parent
    z: -1
    visible: MatusConfig.appearance.shadows.enabled && active
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    blur: Theming.shellShadowBlurMax
    color: Theming.withAlpha(Theming.shellShadowColor, Theming.shellShadowOpacity)
}

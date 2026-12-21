pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations

// Lightweight row background for launcher lists (Material connected cards or Simple pill highlight).
Rectangle {
    id: root

    property int index: -1
    property int currentIndex: -1
    property bool selected: root.index >= 0 && root.index === root.currentIndex
    property bool hovered: false
    property bool pressed: false
    property bool groupFirst: false
    property bool groupLast: false
    property real maxRadius: Theming.radiusLg
    property bool animateTransitions: true

    readonly property bool accentSelected: root.selected && !root._simple
    readonly property color primaryTextColor: root.accentSelected ? Theming.primaryOn : Theming.surfaceOn
    readonly property color secondaryTextColor: root.accentSelected ? Theming.withAlpha(Theming.primaryOn, Theming.opacitySecondary) : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
    readonly property color iconColor: root.accentSelected ? Theming.primaryOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)

    readonly property bool _simple: MatusConfig.launcher.style === "simple"
    readonly property bool _isolated: root.selected || root.hovered
    readonly property bool _afterSelected: root.index >= 0 && root.currentIndex >= 0 && (root.index - 1) === root.currentIndex
    readonly property bool _beforeSelected: root.index >= 0 && root.currentIndex >= 0 && (root.index + 1) === root.currentIndex
    readonly property bool _first: root._isolated || root.groupFirst || root._afterSelected
    readonly property bool _last: root._isolated || root.groupLast || root._beforeSelected
    readonly property real _standaloneRadius: Math.min(root.height / 2, root.maxRadius)
    readonly property real _pressRadius: Theming.radiusMultiplier > 0 ? Math.min(root.height / 2, Math.round(28 * Theming.radiusMultiplier)) : 0
    readonly property real _topRadius: root._simple ? root._standaloneRadius : (root.pressed ? root._pressRadius : (root._first ? root.maxRadius : Theming.radiusSm))
    readonly property real _bottomRadius: root._simple ? root._standaloneRadius : (root.pressed ? root._pressRadius : (root._last ? root.maxRadius : Theming.radiusSm))

    // Suppresses transition animations for one frame when a ListView delegate is recycled.
    function snap(): void {
        animateTransitions = false
        Qt.callLater(function () {
            root.animateTransitions = true
        })
    }

    anchors.fill: parent
    opacity: root.enabled ? 1.0 : Theming.opacityDisabled
    topLeftRadius: root._topRadius
    topRightRadius: root._topRadius
    bottomLeftRadius: root._bottomRadius
    bottomRightRadius: root._bottomRadius
    color: {
        if (root._simple) {
            if (root.selected && root.enabled)
                return Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress)
            if (root.pressed && root.enabled)
                return Theming.withAlpha(Theming.surfaceOn, Theming.opacityPress + Theming.opacityHover)
            if (root.hovered && root.enabled)
                return Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
            return "transparent"
        }
        if (root.selected && root.enabled)
            return Theming.primary
        if (root.pressed && root.enabled)
            return Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)
        if (root.hovered && root.enabled)
            return Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
        return Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
    }

    Behavior on color {
        enabled: root.animateTransitions

        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on topLeftRadius {
        enabled: root.animateTransitions

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on topRightRadius {
        enabled: root.animateTransitions

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomLeftRadius {
        enabled: root.animateTransitions

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomRightRadius {
        enabled: root.animateTransitions

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }
}

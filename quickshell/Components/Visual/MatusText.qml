pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

// Standardized text primitive wrapping Google Sans Flex axes and theme tokens.
Text {
    id: root

    enum Weight {
        Light,
        Regular,
        Medium,
        DemiBold,
        Bold
    }

    property int weight: MatusText.Weight.Regular
    property alias features: root.font.features
    property var axes: null

    // Tracked outside the font group to avoid a fontChanged binding loop.
    property string family: Theming.fontFamily
    property int size: Theming.fontSizeSmall

    // True while this text or any ancestor is scaled or rotated (uses QtRendering).
    readonly property bool transformed: {
        for (var p = root; p; p = p.parent) {
            if (Math.abs(p.scale - 1.0) > 0.001 || p.rotation % 360 !== 0)
                return true
        }
        return false
    }

    function _resolvedAxisWeight() {
        switch (weight) {
        case MatusText.Weight.Light:
            return Theming.fontAxisWeight("light")
        case MatusText.Weight.Regular:
            return Theming.fontAxisWeight("regular")
        case MatusText.Weight.Medium:
            return Theming.fontAxisWeight("medium")
        case MatusText.Weight.DemiBold:
            return Theming.fontAxisWeight("demibold")
        case MatusText.Weight.Bold:
            return Theming.fontAxisWeight("bold")
        default:
            return Theming.fontAxisWeight("regular")
        }
    }

    function _resolvedAxes() {
        if (axes !== null)
            return axes

        // Empty map clears Flex axes on non-variable families without a binding error.
        if (family !== Theming.fontFamily)
            return ({})

        return Theming.fontAxes(root.size, _resolvedAxisWeight(), Theming.fontRoundForSize(root.size))
    }

    function _resolvedWeight() {
        switch (weight) {
        case MatusText.Weight.Light:
            return Theming.fontWeightLight
        case MatusText.Weight.Regular:
            return Theming.fontWeightNormal
        case MatusText.Weight.Medium:
            return Theming.fontWeightMedium
        case MatusText.Weight.DemiBold:
            return Theming.fontWeightDemiBold
        case MatusText.Weight.Bold:
            return Theming.fontWeightBold
        default:
            return Theming.fontWeightNormal
        }
    }

    renderType: root.transformed ? Text.QtRendering : Text.NativeRendering
    antialiasing: true
    smooth: true
    verticalAlignment: Text.AlignVCenter
    font.family: root.family
    font.pixelSize: root.size
    font.variableAxes: _resolvedAxes()
    font.weight: _resolvedWeight()
    color: Theming.surfaceOn
    linkColor: Theming.primary
}

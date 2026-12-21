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
    property alias size: root.font.pixelSize
    property alias features: root.font.features
    property var axes: null

    // Tracked outside the font group to avoid a fontChanged binding loop.
    property string family: Theming.fontFamily

    // True while this text or any ancestor is scaled or rotated (uses QtRendering).
    readonly property bool transformed: {
        for (var p = root; p; p = p.parent) {
            if (Math.abs(p.scale - 1.0) > 0.001 || p.rotation % 360 !== 0)
                return true
        }
        return false
    }

    function _resolvedAxes() {
        if (axes !== null)
            return axes

        // Empty map clears Flex axes on non-variable families without a binding error.
        if (family !== Theming.fontFamily)
            return ({})

        switch (weight) {
        case MatusText.Weight.Light:
            return Theming.fontAxesLight
        case MatusText.Weight.Regular:
            return Theming.fontAxesRegular
        case MatusText.Weight.Medium:
            return Theming.fontAxesMedium
        case MatusText.Weight.DemiBold:
            return Theming.fontAxesDemiBold
        case MatusText.Weight.Bold:
            return Theming.fontAxesBold
        default:
            return Theming.fontAxesRegular
        }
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
    font.pixelSize: Theming.fontSizeSmall
    font.variableAxes: _resolvedAxes()
    font.weight: _resolvedWeight()
    color: Theming.surfaceOn
    linkColor: Theming.primary
}

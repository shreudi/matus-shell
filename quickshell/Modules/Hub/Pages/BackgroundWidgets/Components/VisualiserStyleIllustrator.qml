pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Background.BackgroundWidgets.Media as MediaWidgets

// Live visualiser style preview card using the real BackgroundVisualiser widget
HubIllustratorCard {
    id: root

    readonly property string _activeStyle: MatusConfig.visualiser.style || "wave"
    readonly property var _styleModel: [
        {
            "label": "Pure Wave",
            "value": "wave",
            "icon": "waves"
        },
        {
            "label": "Wave Outlined",
            "value": "wave_outlined",
            "icon": "timeline"
        },
        {
            "label": "Bars",
            "value": "bars",
            "icon": "bar_chart"
        },
        {
            "label": "Ambient Glow",
            "value": "glow",
            "icon": "blur_on"
        },
        {
            "label": "Bars Cap",
            "value": "bars_cap",
            "icon": "equalizer"
        }
    ]

    signal styleSelected(string style)

    function _styleSubtitle(style: string): string {
        if (style === "wave_outlined")
            return "Smooth mountain wave with crisp crest outline"
        if (style === "bars")
            return "Slim capsule-top frequency bars"
        if (style === "glow")
            return "Soft ambient edge glow reacting to bass energy"
        if (style === "bars_cap")
            return "Mirrored capsule bars with smooth falling peak caps"
        return "Filled smooth mountain wave"
    }

    Layout.fillWidth: true
    icon: "cadence"
    title: "Style"
    subtitle: root._styleSubtitle(root._activeStyle)

    // Recessed stage hosting the actual BackgroundVisualiser in simulated preview mode
    ClippingRectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: Math.round(180 * Theming.paddingMultiplier)
        Layout.minimumHeight: Math.round(150 * Theming.paddingMultiplier)
        radius: Math.round(12 * Theming.radiusMultiplier)
        color: root.effTone.bg

        MediaWidgets.BackgroundVisualiser {
            anchors.fill: parent
            visible: root.pageActive
            preview: true
            colorRole: MatusConfig.visualiser.color
            styleOverride: root._activeStyle
            positionOverride: MatusConfig.visualiser.position
        }
    }

    HubOptionGrid {
        Layout.fillWidth: true
        tone: root.effTone
        columns: 3
        tileHeight: Math.round(76 * Theming.paddingMultiplier)
        currentValue: root._activeStyle
        model: root._styleModel
        onSelected: function (value) {
            root.styleSelected(value)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

MatusConnectedRect {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    // Docked popouts are impossible on isolated/transparent bar silhouettes.
    readonly property bool _available: MatusConfig.bar.mode !== "transparent" && !(MatusConfig.bar.mode === "float" && MatusConfig.bar.floatStyle === "isolated") && !(MatusConfig.bar.mode === "connected" && MatusConfig.bar.connectedShape === "isolated")
    readonly property string _mode: _available ? MatusConfig.appearance.popoutMode : "float"

    signal modeSelected(string mode)

    Layout.fillWidth: true
    implicitHeight: Math.round(360 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "picture_in_picture"
            title: "Widget popout mode"
            subtitle: !root._available ? "Connected popouts are unavailable on isolated/transparent bars" : root._mode === "connected" ? "Popouts emerge fused from the bar edge" : "Popouts float detached beside the bar"
            tone: root.effTone
        }

        // The two BarPopoutBackground renders: connected popouts fuse flush to
        // the bar (docked-edge corners 0), float popouts detach fully rounded.
        ClippingRectangle {
            id: popoutArea

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(160 * Theming.paddingMultiplier)
            // Concave junction size where the fused popout meets the bar
            readonly property real _fillet: Math.round(10 * Theming.paddingMultiplier)

            radius: Math.round(12 * Theming.radiusMultiplier)
            color: root.effTone.bg
            opacity: root._available ? 1 : Theming.opacityDisabled

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            // Bar strip
            Rectangle {
                id: barStrip

                x: (parent.width - width) / 2
                y: Math.round(14 * Theming.paddingMultiplier)
                width: parent.width * 0.56
                height: Math.round(14 * Theming.paddingMultiplier)
                radius: height / 2
                color: Theming.surface

                BarIllustratorMarks {
                    anchors.centerIn: parent
                    tone: root.effTone
                }
            }

            // Popout panel — fused with concave fillets at the docked edge
            // (the real blob union flare) vs detached fully rounded
            MatusConcavedRect {
                id: popoutPanel

                readonly property bool _fused: root._mode === "connected"
                readonly property real _fillet: popoutPanel._fused ? popoutArea._fillet : 0

                x: (parent.width - width) / 2
                y: barStrip.y + barStrip.height + (popoutPanel._fused ? 0 : Math.round(12 * Theming.paddingMultiplier))
                width: parent.width * 0.44 + popoutPanel._fillet * 2
                height: Math.round(64 * Theming.paddingMultiplier)
                color: Theming.surface
                bodyX: popoutPanel._fillet
                bodyY: 0
                bodyWidth: width - popoutPanel._fillet * 2
                bodyHeight: height
                topLeftRadius: popoutPanel._fused ? 0 : Theming.radiusLg
                topRightRadius: popoutPanel._fused ? 0 : Theming.radiusLg
                bottomLeftRadius: Theming.radiusLg
                bottomRightRadius: Theming.radiusLg
                fillets: popoutPanel._fused ? [
                    {
                        "x": 0,
                        "y": 0,
                        "size": popoutPanel._fillet,
                        "corner": MatusConcavedRect.CornerEnum.TopRight
                    },
                    {
                        "x": width - popoutPanel._fillet,
                        "y": 0,
                        "size": popoutPanel._fillet,
                        "corner": MatusConcavedRect.CornerEnum.TopLeft
                    }
                ] : []

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }
            }
        }

        HubOptionGrid {
            Layout.fillWidth: true
            tone: root.effTone
            columns: 2
            tileHeight: Math.round(76 * Theming.paddingMultiplier)
            interactive: root._available
            currentValue: root._mode
            model: [
                {
                    "label": "Floating",
                    "value": "float",
                    "icon": "crop_3_2"
                },
                {
                    "label": "Connected",
                    "value": "connected",
                    "icon": "line_curve"
                }
            ]
            onSelected: function (value) {
                root.modeSelected(value)
            }
        }
    }
}

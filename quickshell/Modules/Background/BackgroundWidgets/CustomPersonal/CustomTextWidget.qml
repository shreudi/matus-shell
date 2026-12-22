pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Free desktop text widget; edited from Hub (canvas never takes keyboard focus)
BackgroundWidgetRoot {
    id: root

    property string textColorRole: root.cfg.color

    readonly property var cfg: MatusConfig.backgroundWidgets.customText
    readonly property color textColor: root.textColorRole === "" ? Theming.surfaceOn : Theming.roleColor(root.textColorRole)
    readonly property string fontStyle: root.cfg.fontStyle || "regular"

    widgetScale: MatusConfig.backgroundWidgets.customText.scale ?? 1.0

    implicitWidth: displayText.implicitWidth
    implicitHeight: displayText.implicitHeight
    width: implicitWidth
    height: implicitHeight

    MatusText {
        id: displayText

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        // Optical centering: variable-font line boxes carry excess space
        // below the baseline (same reason StackedClock pulls lines up)
        anchors.verticalCenterOffset: Math.round(-root.cfg.fontSize * 0.1)
        text: root.cfg.content !== "" ? root.cfg.content : "Your text"
        color: root.textColor
        opacity: root.cfg.content !== "" ? 1.0 : 0.5
        size: root.cfg.fontSize
        weight: {
            switch (root.fontStyle) {
            case "bold":
            case "slanted":
                return MatusText.Weight.Bold
            case "thin":
                return MatusText.Weight.Light
            case "smooth":
                return MatusText.Weight.DemiBold
            default:
                return MatusText.Weight.Regular
            }
        }
        axes: {
            switch (root.fontStyle) {
            case "bold":
                return ({
                        "wght": 700,
                        "wdth": 100,
                        "slnt": 0,
                        "ROND": 0
                    })
            case "thin":
                return ({
                        "wght": 200,
                        "wdth": 100,
                        "slnt": 0,
                        "ROND": 0
                    })
            case "slanted":
                return ({
                        "wght": 800,
                        "wdth": 100,
                        "slnt": -10
                    })
            case "smooth":
                return ({
                        "wght": 600,
                        "wdth": 100,
                        "slnt": 0,
                        "ROND": 100,
                        "opsz": 144
                    })
            default:
                return ({
                        "wght": 400,
                        "wdth": 100,
                        "slnt": 0,
                        "ROND": 0
                    })
            }
        }
        horizontalAlignment: root.cfg.alignment === "left" ? Text.AlignLeft : (root.cfg.alignment === "right" ? Text.AlignRight : Text.AlignHCenter)
    }
}

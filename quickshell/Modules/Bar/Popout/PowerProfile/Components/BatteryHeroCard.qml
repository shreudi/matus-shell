pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

Rectangle {
    id: root

    property bool active: false

    readonly property bool onAc: !MatusBatteryService.isPresent
    readonly property bool warning: MatusBatteryService.status === "Discharging" && MatusBatteryService.percentage < 20
    readonly property color container: root.warning ? Theming.errorContainer : Theming.primaryContainer
    readonly property color containerOn: root.warning ? Theming.errorContainerOn : Theming.primaryContainerOn
    readonly property bool showTime: MatusBatteryService.timeRemaining === "Charged" || (MatusBatteryService.timeRemaining !== "--" && MatusBatteryService.timeRemaining !== "")
    readonly property string caption: {
        if (!MatusBatteryService.isPresent)
            return "Running on AC Power"
        if (MatusBatteryService.isFull)
            return "Fully charged"
        if (!root.showTime)
            return MatusBatteryService.status
        return MatusBatteryService.status + " · " + MatusBatteryService.timeRemaining + (MatusBatteryService.isCharging ? " to full" : " left")
    }

    property real liquidReveal: root.active ? 1.0 : 0.0
    property bool morphed: false

    onActiveChanged: {
        if (!root.active)
            root.morphed = false
    }

    radius: Theming.radiusLg
    // Translucent accent wash — the lighter upper band of the duotone
    color: Theming.withAlpha(root.container, 0.45)

    Behavior on liquidReveal {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    // Liquid wave band rising to the current battery level
    LiquidBand {
        anchors.fill: parent
        fillLevel: (MatusBatteryService.isPresent ? MatusBatteryService.percentage : 98) / 100 * root.liquidReveal
        waveColor: root.container
        cornerRadius: root.radius
        active: root.active

        Behavior on waveColor {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingSm

        // Charge badge
        MatusIconButton {
            id: chargeBadge

            buttonSize: Math.round(44 * Theming.paddingMultiplier)
            iconName: MatusBatteryService.levelGlyph
            iconSize: Theming.iconSizeLg
            clickable: false
            active: root.morphed
            restShape: MaterialShape.Shape.Circle
            morphShape: root.warning ? MaterialShape.Shape.Boom : MatusBatteryService.isCharging ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Cookie7Sided
            bgColor: root.containerOn
            iconColor: root.container
            opacity: 0.0

            transform: Translate {
                id: shapeSlide
            }
        }

        MatusText {
            id: modelText

            text: MatusBatteryService.modelName
            color: root.containerOn
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.DemiBold
            elide: Text.ElideRight
            opacity: 0.0
            Layout.fillWidth: true
        }

        MatusText {
            id: percentText

            text: MatusBatteryService.isPresent ? (MatusBatteryService.percentage + "%") : "AC"
            color: root.containerOn
            size: Math.round(44 * Theming.fontMultiplier)
            axes: ({
                    "wght": 900,
                    "wdth": 100
                })
            opacity: 0.0
            scale: 0.9
        }

        MatusText {
            id: captionText

            text: root.caption
            color: Theming.withAlpha(root.containerOn, Theming.opacitySecondary)
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            opacity: 0.0
        }
    }

    RevealAnim {
        target: chargeBadge
        trigger: root.active
        slide: shapeSlide
        vertical: true
        offset: Math.round(18 * Theming.paddingMultiplier)
        delayBase: 80
    }

    RevealAnim {
        target: modelText
        trigger: root.active
        delayBase: 160
    }

    RevealAnim {
        target: percentText
        trigger: root.active
        fromScale: 0.9
        delayBase: 160
    }

    RevealAnim {
        target: captionText
        trigger: root.active
        delayBase: 200
    }

    // Leap/morph fires a beat into the reveal
    Timer {
        interval: MatusMotion.scaledMs(260)
        running: root.active
        onTriggered: root.morphed = true
    }
}

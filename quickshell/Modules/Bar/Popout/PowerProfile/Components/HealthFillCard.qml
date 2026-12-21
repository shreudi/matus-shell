pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: root

    property bool active: false

    readonly property bool onAc: !MatusBatteryService.isPresent
    readonly property bool healthSupported: MatusBatteryService.isPresent && MatusBatteryService.healthSupported
    readonly property string condition: !root.healthSupported ? "Good" : (MatusBatteryService.healthPercentage >= 80 ? "Good" : MatusBatteryService.healthPercentage >= 60 ? "Fair" : "Poor")
    readonly property real fillRatio: root.onAc ? 0.98 : (!root.healthSupported ? 0.98 : MatusBatteryService.healthPercentage / 100)
    property real revealProgress: root.active ? 1.0 : 0.0

    radius: Theming.radiusLg
    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

    Behavior on revealProgress {
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    // Fill track
    Item {
        id: track

        anchors.fill: parent
        anchors.margins: Theming.panelPadding

        Rectangle {
            id: unfilled

            anchors.fill: parent
            radius: height / 2
            color: Theming.withAlpha(Theming.secondaryContainer, MatusConfig.appearance.layerTransparency)
        }

        Rectangle {
            id: fill

            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: parent.width * root.revealProgress * root.fillRatio
            radius: height / 2
            color: Theming.primary

            MatusText {
                id: fillText

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - Theming.spacingMd * 2)
                text: root.onAc ? "Running on AC Power" : (!root.healthSupported ? "Battery Health · Normal" : "Health " + MatusBatteryService.healthPercentage + "% · " + root.condition)
                color: Theming.primaryOn
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight
                opacity: 0.0
            }
        }
    }

    RevealAnim {
        target: fillText
        trigger: root.active
        delayBase: 240
    }
}

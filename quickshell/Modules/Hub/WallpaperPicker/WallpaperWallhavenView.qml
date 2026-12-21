pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

Item {
    id: root

    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    Component.onCompleted: {
        if (visible)
            Qt.callLater(cascade.restart)
    }

    onVisibleChanged: {
        if (visible)
            cascade.restart()
        else
            cascade.reset()
    }

    MatusCascade {
        id: cascade

        count: 4
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Theming.spacingLg
        width: Math.min(parent.width - (Theming.spacingXl * 2), Math.round(520 * Theming.paddingMultiplier))

        MaterialShapeIcon {
            id: wallhavenIcon

            readonly property real _t: cascade.tFor(0)

            Layout.alignment: Qt.AlignHCenter
            shape: MaterialShape.Shape.Clover8Leaf
            restShape: MaterialShape.Shape.Clover8Leaf
            iconName: "explore"
            iconSize: Math.round(44 * Theming.fontMultiplier)
            padding: Math.round(24 * Theming.paddingMultiplier)
            containerColor: root.effTone.acc
            iconColor: root.effTone.accOn
            opacity: _t
            scale: _t
            transform: Translate {
                y: (1.0 - wallhavenIcon._t) * Math.round(17 * Theming.paddingMultiplier)
            }
        }

        MatusText {
            id: wallhavenTitle

            readonly property real _t: cascade.tFor(1)

            Layout.alignment: Qt.AlignHCenter
            text: "Wallhaven Integration"
            size: Theming.fontSizeLarge
            weight: MatusText.Weight.Bold
            horizontalAlignment: Text.AlignHCenter
            opacity: _t
            scale: _t
            transform: Translate {
                y: (1.0 - wallhavenTitle._t) * Math.round(17 * Theming.paddingMultiplier)
            }
        }

        MatusText {
            id: wallhavenDesc

            readonly property real _t: cascade.tFor(2)

            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            text: "Browse, filter, and apply high-resolution community wallpapers directly from Wallhaven with seamless one-click downloads and instant theming."
            color: root.effTone.onVariant
            size: Theming.fontSizeSmall
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            opacity: _t
            scale: _t
            transform: Translate {
                y: (1.0 - wallhavenDesc._t) * Math.round(17 * Theming.paddingMultiplier)
            }
        }

        Rectangle {
            id: wallhavenBadge

            readonly property real _t: cascade.tFor(3)

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: statusRow.implicitWidth + (Theming.spacingMd * 2)
            implicitHeight: Math.round(36 * Theming.paddingMultiplier)
            radius: height / 2
            color: root.effTone.well
            opacity: _t
            scale: _t
            transform: Translate {
                y: (1.0 - wallhavenBadge._t) * Math.round(17 * Theming.paddingMultiplier)
            }

            RowLayout {
                id: statusRow

                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusIcon {
                    text: "construction"
                    font.pixelSize: Theming.iconSizeSm
                    color: root.effTone.acc
                }

                MatusText {
                    text: "Under active development · Coming soon"
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    color: root.effTone.on
                }
            }
        }
    }
}

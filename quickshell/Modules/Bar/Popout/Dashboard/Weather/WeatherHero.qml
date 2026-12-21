pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Visual

Item {
    id: root

    property bool isOpen: false
    readonly property int heroPadding: Math.round(18 * Theming.paddingMultiplier)

    // Background card shapes
    RowLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        Rectangle {
            Layout.fillHeight: true
            implicitWidth: primaryContent.implicitWidth + root.heroPadding * 2
            radius: Theming.radiusLg
            color: Theming.primaryContainer
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
        }
    }

    // Atmospheric particle artwork shared across both cards with dual-card mask
    WeatherHeroArtwork {
        anchors.fill: parent
        isOpen: root.isOpen
        primaryWidth: primaryContent.implicitWidth + root.heroPadding * 2
    }

    // Hero content row: primary card on left, daily forecast / divider / details on right
    RowLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        Item {
            Layout.fillHeight: true
            implicitWidth: primaryContent.implicitWidth + root.heroPadding * 2

            WeatherHeroPrimary {
                id: primaryContent

                anchors.fill: parent
                anchors.margins: root.heroPadding
                isOpen: root.isOpen
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.heroPadding
                spacing: Theming.spacing

                WeatherHeroDaily {
                    Layout.fillHeight: true
                    Layout.leftMargin: -Math.round(4 * Theming.paddingMultiplier)
                    isOpen: root.isOpen
                }

                MatusWavyDivider {
                    Layout.fillHeight: true
                    Layout.leftMargin: Theming.spacingMd
                    Layout.rightMargin: Theming.spacingMd
                    frequency: 6.0
                    lineColor: Theming.primaryContainer
                    running: root.isOpen
                }

                WeatherHeroDetails {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    isOpen: root.isOpen
                }
            }
        }
    }
}

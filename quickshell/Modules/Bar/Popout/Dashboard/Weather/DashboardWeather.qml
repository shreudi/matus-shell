pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core

Item {
    id: root

    property bool isOpen: false
    readonly property int heroHeight: Math.round(240 * Theming.paddingMultiplier)

    implicitWidth: Math.round(700 * Theming.paddingMultiplier)
    implicitHeight: heroHeight + Theming.spacingMd + hourly.implicitHeight

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        // Hero card: big typography / condition shapes / 7-day forecast list
        WeatherHero {
            Layout.fillWidth: true
            Layout.preferredHeight: root.heroHeight
            isOpen: root.isOpen
        }

        // Hourly forecast strip
        WeatherHourly {
            id: hourly

            Layout.fillWidth: true
            isOpen: root.isOpen
        }
    }
}

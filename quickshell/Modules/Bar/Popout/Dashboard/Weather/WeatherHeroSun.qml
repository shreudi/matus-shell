pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

ColumnLayout {
    id: root

    property bool isOpen: false

    function resetEntrance() {
        sunAnim.reset()
    }

    function startEntrance() {
        sunAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    spacing: 0

    FadeAnim {
        id: sunAnim

        target: root
        delayBase: 200
    }

    ColumnLayout {
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Theming.spacingMd

        // Top section: Sunrise
        ColumnLayout {
            spacing: Theming.spacingXs

            RowLayout {
                spacing: Math.round(4 * Theming.spacingMultiplier)

                MatusIcon {
                    text: "wb_twilight"
                    font.pixelSize: Theming.iconSizeLg
                    color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                }

                MatusText {
                    text: "Sunrise"
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.Medium
                    color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                }
            }

            MatusText {
                text: MatusWeatherService.sunrise || "--:--"
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                color: Theming.primaryContainerOn
            }
        }

        // Bottom section: Sunset
        ColumnLayout {
            spacing: Theming.spacingXs

            RowLayout {
                spacing: Math.round(4 * Theming.spacingMultiplier)

                MatusIcon {
                    text: "nights_stay"
                    font.pixelSize: Theming.iconSizeLg
                    color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                }

                MatusText {
                    text: "Sunset"
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.Medium
                    color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                }
            }

            MatusText {
                text: MatusWeatherService.sunset || "--:--"
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                color: Theming.primaryContainerOn
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Tall condensed poster clock widget (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    property bool showCard: MatusConfig.backgroundWidgets.clock.poster.showCard
    property string backgroundColorRole: MatusConfig.backgroundWidgets.clock.poster.backgroundColor
    property string textColorRole: MatusConfig.backgroundWidgets.clock.poster.textColor

    readonly property real baseWidth: 200
    readonly property real baseHeight: 248
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property date now: clock.date
    readonly property string hourText: {
        const h = root.now.getHours()
        return root.is12Hour ? String(h % 12 === 0 ? 12 : h % 12) : String(h).padStart(2, "0")
    }
    readonly property string minuteText: String(root.now.getMinutes()).padStart(2, "0")
    readonly property color cardColor: Theming.withAlpha(Theming.roleColor(root.backgroundColorRole), 0.30)
    readonly property color figureColor: Theming.roleColor(root.textColorRole)

    widgetScale: MatusConfig.backgroundWidgets.clock.poster.scale ?? 1.0
    marginBaseX: root.baseWidth
    marginBaseY: root.baseHeight

    implicitWidth: root.baseWidth
    implicitHeight: root.baseHeight
    width: implicitWidth
    height: implicitHeight

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    FontLoader {
        id: posterFont

        source: Qt.resolvedUrl("../../../../assets/fonts/LucidPoster.ttf")
    }

    // Supersampled for crisp scaling
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Item {
            id: stage

            // LucidPoster figures stand 0.7em tall; the widest pair ("44") runs 1.18em
            readonly property real capEm: 0.7
            readonly property real gapEm: 0.056
            readonly property real pad: 18 * root.renderScale
            readonly property int px: Math.round(Math.min((stage.height - stage.pad * 2) / (stage.capEm * 2 + stage.gapEm), (stage.width - stage.pad * 2) / 1.18))
            readonly property real capH: stage.px * stage.capEm
            readonly property real gap: stage.px * stage.gapEm
            readonly property real headroom: (stage.height - stage.capH * 2 - stage.gap) / 2

            anchors.fill: parent

            // Subtle translucent rounded card
            Rectangle {
                anchors.fill: parent
                visible: root.showCard
                radius: 28 * root.renderScale
                color: root.cardColor
            }

            // Stacked hour and minute figures centered by tight ink bounds
            Repeater {
                model: 2

                // matus-text-keep: LucidPoster condensed display font requires TextMetrics tightBoundingRect ink centering
                Text {
                    id: figure

                    required property int index

                    x: Math.round((stage.width - metrics.tightBoundingRect.width) / 2 - metrics.tightBoundingRect.x)
                    y: Math.round(stage.headroom + stage.capH * (figure.index + 1) + stage.gap * figure.index - figure.baselineOffset)
                    color: root.figureColor
                    font.family: posterFont.status === FontLoader.Ready ? posterFont.name : Theming.fontFamily
                    font.pixelSize: stage.px
                    font.weight: Font.Bold
                    renderType: Math.abs(root.widgetScale - 1.0) > 0.001 ? Text.QtRendering : Text.NativeRendering
                    text: figure.index === 0 ? root.hourText : root.minuteText

                    TextMetrics {
                        id: metrics

                        font: figure.font
                        text: figure.text
                    }
                }
            }
        }
    }
}

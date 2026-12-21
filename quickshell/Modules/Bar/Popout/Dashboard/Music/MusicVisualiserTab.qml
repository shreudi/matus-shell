pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Modules.Bar.Popout.Dashboard.Components

Item {
    id: root

    property bool isOpen: false
    property var player: null
    readonly property int spectrumBarCount: 28
    readonly property int minBarHeight: Math.max(3, Math.round(4 * Theming.paddingMultiplier))
    readonly property real maxBarHeight: Math.round(68 * Theming.paddingMultiplier)

    // Downsampled Cava spectrum heights
    readonly property var spectrumHeights: {
        const count = root.spectrumBarCount
        const minH = root.minBarHeight
        const maxH = root.maxBarHeight

        // Guard before reading cavaData: an early read registers the binding
        // dependency, re-evaluating (and allocating) at every cava tick while
        // the tab is hidden on the warm loader
        if (!root.isOpen)
            return new Array(count).fill(minH)

        const data = MatusCavaService.cavaData
        const dataLen = data.length

        if (dataLen === 0)
            return new Array(count).fill(minH)

        const heights = new Array(count)
        const binSize = dataLen / count

        for (let i = 0; i < count; i++) {
            const start = Math.floor(i * binSize)
            const end = Math.min(dataLen, Math.max(start + 1, Math.floor((i + 1) * binSize)))
            let sum = 0
            for (let j = start; j < end; j++)
                sum += data[j]
            const avg = sum / Math.max(1, end - start)
            const val = Math.min(1.0, Math.max(0, avg * 1.35))
            heights[i] = Math.max(minH, Math.round(val * maxH))
        }
        return heights
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theming.spacingSm
        spacing: Theming.spacingSm

        // Top area: Large Vinyl Disc & Spoke Halo
        Item {
            id: discArea

            Layout.fillWidth: true
            Layout.fillHeight: true

            VinylDisc {
                anchors.fill: parent
                isOpen: root.isOpen
                player: root.player
                // move it abit down so looks centered
                transform: Translate {
                    y: Math.round(12 * Theming.paddingMultiplier)
                }
                discSize: Math.round(180 * Theming.paddingMultiplier)
                ringGap: Math.round(3 * Theming.paddingMultiplier)
                hubSize: Math.round(68 * Theming.paddingMultiplier)
                hubToothWidth: Math.round(6 * Theming.paddingMultiplier)
                axleSize: Math.round(14 * Theming.paddingMultiplier)
                artSourceSize: 384
                haloDelayBase: 250
                reelDelayBase: 150
                fallbackIconSize: Theming.iconSizeXXl
            }
        }

        // Bottom area: Symmetrical CAVA Spectrum Bars
        Item {
            id: spectrumArea

            Layout.fillWidth: true
            Layout.preferredHeight: root.maxBarHeight + Math.round(12 * Theming.paddingMultiplier)

            transform: Translate {
                id: spectrumSlide
            }

            RevealAnim {
                target: spectrumArea
                trigger: root.isOpen
                slide: spectrumSlide
                vertical: true
                offset: Math.round(16 * Theming.paddingMultiplier)
                delayBase: 100
            }

            RowLayout {
                anchors.centerIn: parent
                spacing: Math.round(4 * Theming.spacingMultiplier)

                Repeater {
                    model: root.spectrumBarCount

                    Item {
                        id: barSlot

                        required property int index

                        Layout.preferredWidth: Math.round(7 * Theming.paddingMultiplier)
                        Layout.preferredHeight: root.maxBarHeight
                        Layout.alignment: Qt.AlignVCenter

                        // Heights land at the cava tick (daemon-smoothed already);
                        // no per-bar Behavior — it would restart ~60x/sec and never settle
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: root.spectrumHeights[barSlot.index] ?? root.minBarHeight
                            radius: width / 2
                            color: {
                                const frac = barSlot.index / Math.max(1, root.spectrumBarCount - 1)
                                if (frac < 0.5)
                                    return Theming.mix(Theming.primary, Theming.secondary, frac * 2)
                                return Theming.mix(Theming.primary, Theming.primaryContainer, (frac - 0.5) * 2)
                            }
                            opacity: MatusCavaService.isSilent ? 0.35 : 0.95
                        }
                    }
                }
            }
        }
    }
}

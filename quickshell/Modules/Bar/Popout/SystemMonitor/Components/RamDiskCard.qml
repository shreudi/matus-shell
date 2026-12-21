import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Rectangle {
    id: card

    property bool isOpen: false

    function resetEntrance() {
        ramTextAnim.reset()
        diskTextAnim.reset()
        ramLabelAnim.reset()
        diskLabelAnim.reset()
    }

    function startEntrance() {
        ramTextAnim.start()
        diskTextAnim.start()
        ramLabelAnim.start()
        diskLabelAnim.start()
    }

    function getDiskText() {
        var used = MatusResourceService.diskUsedGb
        var total = MatusResourceService.diskTotalGb
        if (total <= 0)
            return ""
        var totalStr = total >= 900 ? (total / 1024).toFixed(1) + " TB" : Math.round(total) + " GB"
        return used.toFixed(1) + " / " + totalStr
    }

    function getMemoryText() {
        if (MatusResourceService.memTotalMb <= 0)
            return ""
        return (MatusResourceService.memUsedMb / 1024).toFixed(1) + " / " + Math.round(MatusResourceService.memTotalMb / 1024) + " GB"
    }

    color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
    radius: Theming.radiusLg

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingMd

        // RAM Section — content block centered within its half of the card
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingSm

                // Metric ring
                Item {
                    Layout.preferredWidth: Math.round(52 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(52 * Theming.paddingMultiplier)
                    Layout.alignment: Qt.AlignHCenter

                    MatusCircularProgress {
                        anchors.fill: parent
                        value: MatusResourceService.memUsage / 100
                        revealActive: card.isOpen
                        revealDelay: 160
                        size: Math.round(52 * Theming.paddingMultiplier)
                        gap: Math.round(10 * Theming.paddingMultiplier)
                        thickness: Math.max(3, Math.round(4 * Theming.paddingMultiplier))
                        indicatorColor: (MatusResourceService.memUsage >= MatusConfig.bar.widgets.monitors.memoryWarningThreshold) ? Theming.error : Theming.primary
                        trackColor: Theming.withAlpha(Theming.primaryContainer, 0.75)
                        showStopIndicator: true
                        iconName: "memory_alt"
                        iconColor: Theming.surfaceOn
                    }
                }

                MatusText {
                    id: ramTitle

                    text: "RAM"
                    size: Theming.fontSizeLarge
                    axes: ({
                            "wght": 900,
                            "wdth": 100
                        })
                    opacity: 0.0
                    scale: 0.9
                    Layout.alignment: Qt.AlignHCenter
                }

                MatusText {
                    id: ramValue

                    text: card.getMemoryText()
                    color: Theming.withAlpha(Theming.surfaceOn, 0.7)
                    size: Theming.fontSizeSmaller
                    opacity: 0.0
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }

        // DISK Section — content block centered within its half of the card
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingSm

                // Metric ring
                Item {
                    Layout.preferredWidth: Math.round(52 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(52 * Theming.paddingMultiplier)
                    Layout.alignment: Qt.AlignHCenter

                    MatusCircularProgress {
                        anchors.fill: parent
                        value: MatusResourceService.diskUsage / 100
                        revealActive: card.isOpen
                        revealDelay: 160
                        size: Math.round(52 * Theming.paddingMultiplier)
                        gap: Math.round(10 * Theming.paddingMultiplier)
                        thickness: Math.max(3, Math.round(4 * Theming.paddingMultiplier))
                        indicatorColor: Theming.primary
                        trackColor: Theming.withAlpha(Theming.primaryContainer, 0.75)
                        showStopIndicator: false
                        iconName: "storage"
                        iconColor: Theming.surfaceOn
                    }
                }

                MatusText {
                    id: diskTitle

                    text: "DISK"
                    size: Theming.fontSizeLarge
                    axes: ({
                            "wght": 900,
                            "wdth": 100
                        })
                    opacity: 0.0
                    scale: 0.9
                    Layout.alignment: Qt.AlignHCenter
                }

                MatusText {
                    id: diskValue

                    text: card.getDiskText()
                    color: Theming.withAlpha(Theming.surfaceOn, 0.7)
                    size: Theming.fontSizeSmaller
                    opacity: 0.0
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }

    PopAnim {
        id: ramTextAnim

        target: ramTitle
        delayBase: 160
    }

    PopAnim {
        id: diskTextAnim

        target: diskTitle
        delayBase: 160
    }

    FadeAnim {
        id: ramLabelAnim

        target: ramValue
        delayBase: 200
    }

    FadeAnim {
        id: diskLabelAnim

        target: diskValue
        delayBase: 200
    }
}

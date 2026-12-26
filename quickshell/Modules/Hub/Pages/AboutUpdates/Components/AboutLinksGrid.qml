pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Visual
import qs.Modules.Hub

// Responsive 3-card links grid for matus-shell, matus-dots, and the active distribution.
GridLayout {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("about")
    readonly property string _distroDisplayUrl: root._cleanUrl(MatusAboutService.distroHomeUrl)

    function _cleanUrl(raw: string): string {
        if (!raw)
            return ""
        return raw.replace(/^https?:\/\//i, "").replace(/\/+$/, "")
    }

    columns: width < Math.round(520 * Theming.paddingMultiplier) ? 1 : 3
    columnSpacing: Math.round(8 * Theming.spacingMultiplier)
    rowSpacing: Math.round(8 * Theming.spacingMultiplier)

    // matus-shell card
    LinkCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        tone: root.effTone
        iconName: "terminal"
        title: "matus-shell"
        subtitle: "github.com/shreudi/matus-shell"
        links: [
            {
                label: "GitHub",
                icon: "open_in_new",
                url: "https://github.com/shreudi/matus-shell"
            },
            {
                label: "Issues",
                icon: "bug_report",
                url: "https://github.com/shreudi/matus-shell/issues"
            },
            {
                label: "Docs",
                icon: "menu_book",
                url: "https://github.com/shreudi/matus-shell#readme"
            }
        ]
    }

    // matus-dots card
    LinkCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        tone: root.effTone
        iconName: "palette"
        title: "matus-dots"
        subtitle: "github.com/shreudi/matus-dots"
        links: [
            {
                label: "GitHub",
                icon: "open_in_new",
                url: "https://github.com/shreudi/matus-dots"
            },
            {
                label: "Issues",
                icon: "bug_report",
                url: "https://github.com/shreudi/matus-dots/issues"
            }
        ]
    }

    // Distribution card
    LinkCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        tone: root.effTone
        iconName: "computer"
        imageUrl: MatusSystemService.osLogoResolved ? MatusSystemService.osLogo : ""
        title: MatusAboutService.distro
        subtitle: root._distroDisplayUrl !== "" ? root._distroDisplayUrl : "Linux distribution"
        links: {
            const list = []
            if (MatusAboutService.distroHomeUrl) {
                list.push({
                    label: "Home",
                    icon: "home",
                    url: MatusAboutService.distroHomeUrl
                })
            }
            if (MatusAboutService.distroDocsUrl) {
                list.push({
                    label: "Docs",
                    icon: "menu_book",
                    url: MatusAboutService.distroDocsUrl
                })
            }
            if (MatusAboutService.distroBugsUrl) {
                list.push({
                    label: "Bugs",
                    icon: "bug_report",
                    url: MatusAboutService.distroBugsUrl
                })
            }
            return list
        }
    }

    component LinkCard: Rectangle {
        id: card

        property var tone: null
        property string iconName: ""
        property string imageUrl: ""
        property string title: ""
        property string subtitle: ""
        property var links: []

        readonly property var _tone: card.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("about")

        implicitHeight: cardCol.implicitHeight + Math.round(28 * Theming.paddingMultiplier)
        radius: Math.round(20 * Theming.radiusMultiplier)
        color: card._tone.row

        ColumnLayout {
            id: cardCol

            anchors.fill: parent
            anchors.margins: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * Theming.spacingMultiplier)

                Rectangle {
                    Layout.preferredWidth: Math.round(36 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(36 * Theming.paddingMultiplier)
                    radius: Math.round(12 * Theming.radiusMultiplier)
                    color: card._tone.bg

                    Image {
                        id: cardLogoImg

                        visible: card.imageUrl !== "" && status === Image.Ready
                        anchors.centerIn: parent
                        width: Math.round(20 * Theming.fontMultiplier)
                        height: Math.round(20 * Theming.fontMultiplier)
                        source: card.imageUrl
                        sourceSize: Qt.size(Math.round(20 * Theming.fontMultiplier * Screen.devicePixelRatio), Math.round(20 * Theming.fontMultiplier * Screen.devicePixelRatio))
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                    }

                    MatusIcon {
                        visible: cardLogoImg.status !== Image.Ready
                        anchors.centerIn: parent
                        text: card.iconName
                        font.pixelSize: Theming.iconSize
                        color: card._tone.acc
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(1 * Theming.spacingMultiplier)

                    MatusText {
                        Layout.fillWidth: true
                        text: card.title
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.DemiBold
                        color: card._tone.on
                        elide: Text.ElideRight
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: card.subtitle
                        size: Theming.fontSizeSmallest
                        color: card._tone.onVariant
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            }

            Flow {
                Layout.fillWidth: true
                visible: card.links.length > 0
                spacing: Math.round(6 * Theming.spacingMultiplier)

                Repeater {
                    model: card.links

                    MatusChip {
                        required property var modelData

                        size: MatusChip.Size.XXS
                        tone: card._tone
                        text: modelData.label || ""
                        iconName: modelData.icon || ""
                        customColor: card._tone.well
                        customTextColor: card._tone.on
                        customIconColor: card._tone.acc
                        onClicked: {
                            if (modelData.url)
                                Qt.openUrlExternally(modelData.url)
                        }
                    }
                }
            }
        }
    }
}

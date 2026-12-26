pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Hub

// Compact horizontal user account card with clickable avatar picker, host, uptime, and distro pill.
Rectangle {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("about")
    readonly property int _avatarSize: Math.round(58 * Theming.paddingMultiplier)
    readonly property int _ringPad: Math.max(2, Math.round(2 * Theming.paddingMultiplier))

    implicitWidth: parent ? parent.width : 0
    implicitHeight: userRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)
    radius: Math.round(20 * Theming.radiusMultiplier)
    color: root.effTone.row

    RowLayout {
        id: userRow

        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        // Clickable avatar with tonal accent ring (zero borders)
        Item {
            Layout.preferredWidth: root._avatarSize + root._ringPad * 2
            Layout.preferredHeight: root._avatarSize + root._ringPad * 2
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: pfpMA.containsMouse ? root.effTone.acc : Theming.withAlpha(root.effTone.acc, 0.45)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusMaskedImage {
                id: faceImage

                anchors.centerIn: parent
                width: root._avatarSize
                height: root._avatarSize
                radius: width / 2
                color: root.effTone.bg
                source: MatusFaceService.faceUrl
                sourceSize: Qt.size(Math.round(root._avatarSize * Screen.devicePixelRatio * 2), Math.round(root._avatarSize * Screen.devicePixelRatio * 2))
                cache: false
                fallbackIcon: "person"
                fallbackIconColor: root.effTone.on
                fallbackIconSize: Math.round(root._avatarSize * 0.46)
            }

            // Hover-darken scrim
            Rectangle {
                anchors.centerIn: parent
                width: root._avatarSize
                height: root._avatarSize
                radius: width / 2
                color: Theming.scrim
                opacity: pfpMA.containsMouse ? Theming.opacityScrim : 0.0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Centered camera affordance on hover
            MatusIcon {
                anchors.centerIn: parent
                text: "photo_camera"
                font.pixelSize: Theming.iconSizeMd
                color: Theming.isDark ? Theming.surfaceOn : Theming.inverseOnSurface
                opacity: pfpMA.containsMouse ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MouseArea {
                id: pfpMA

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    MatusSoundService.playUi("ui-click")
                    MatusFaceService.pickImage()
                }
            }
        }

        // User identity and live uptime
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(3 * Theming.spacingMultiplier)

            MatusText {
                Layout.fillWidth: true
                text: MatusSystemService.username
                size: Theming.fontSizeLarger
                weight: MatusText.Weight.DemiBold
                color: root.effTone.on
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * Theming.spacingMultiplier)

                MatusText {
                    text: MatusSystemService.username + "@" + MatusAboutService.hostname
                    font.family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    color: root.effTone.onVariant
                    elide: Text.ElideRight
                }

                MatusText {
                    text: "•"
                    size: Theming.fontSizeSmaller
                    color: root.effTone.onVariant
                    opacity: Theming.opacityHint
                }

                RowLayout {
                    spacing: Math.round(4 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: "schedule"
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                        color: root.effTone.acc
                    }

                    MatusText {
                        text: "Up " + MatusSystemService.uptimeString
                        size: Theming.fontSizeSmaller
                        color: root.effTone.onVariant
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Distro badge pill
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            visible: root.width >= Math.round(460 * Theming.paddingMultiplier)
            implicitHeight: Math.round(34 * Theming.paddingMultiplier)
            implicitWidth: distroRow.implicitWidth + Math.round(22 * Theming.paddingMultiplier)
            radius: implicitHeight / 2
            color: root.effTone.well

            RowLayout {
                id: distroRow

                anchors.centerIn: parent
                spacing: Math.round(7 * Theming.spacingMultiplier)

                Image {
                    id: distroLogoImg

                    visible: MatusSystemService.osLogoResolved && status === Image.Ready
                    Layout.preferredWidth: Math.round(18 * Theming.fontMultiplier)
                    Layout.preferredHeight: Math.round(18 * Theming.fontMultiplier)
                    source: MatusSystemService.osLogoResolved ? MatusSystemService.osLogo : ""
                    sourceSize: Qt.size(Math.round(18 * Theming.fontMultiplier * Screen.devicePixelRatio), Math.round(18 * Theming.fontMultiplier * Screen.devicePixelRatio))
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }

                MatusIcon {
                    visible: distroLogoImg.status !== Image.Ready
                    text: "computer"
                    font.pixelSize: Math.round(16 * Theming.fontMultiplier)
                    color: root.effTone.acc
                }

                MatusText {
                    text: MatusAboutService.distro
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    color: root.effTone.on
                    elide: Text.ElideRight
                    Layout.maximumWidth: Math.round(180 * Theming.paddingMultiplier)
                }
            }
        }
    }
}

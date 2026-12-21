pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Hub.Components

// User account view: PFP picker, username, uptime, and distro
HubPageBase {
    id: root

    title: "User Account"
    isSubPage: true

    // Centered profile card
    Item {
        implicitWidth: parent ? parent.width : 0
        implicitHeight: childrenRect.height

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 360 * Theming.paddingMultiplier)
            spacing: Theming.spacingLg

            // Large PFP with hover-darken + edit affordance.
            // 206px base matches LockscreenSurface avatar for visual continuity.
            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.round(206 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(206 * Theming.paddingMultiplier)

                MatusMaskedImage {
                    id: faceImage

                    anchors.fill: parent
                    radius: width / 2
                    color: Theming.shellSurface
                    source: MatusFaceService.faceUrl
                    sourceSize: Qt.size(412, 412)
                    cache: false
                    fallbackIcon: "person"
                    fallbackIconColor: Theming.surfaceOn
                    fallbackIconSize: Math.round(parent.width * 0.35)
                }

                // Hover-darken overlay (matches StyleHome literal 0.35)
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theming.scrim
                    opacity: (pfpMA.containsMouse && faceImage.status === Image.Ready) ? 0.35 : 0.0

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                // Centered edit icon, fades in on hover
                MatusIcon {
                    anchors.centerIn: parent
                    text: "photo_camera"
                    font.pixelSize: Theming.iconSizeXl
                    color: Theming.surfaceOn
                    opacity: (pfpMA.containsMouse && faceImage.status === Image.Ready) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                // Border ring (matches LockscreenSurface)
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: root.tone ? root.tone.acc : Theming.primary
                    border.width: Math.max(1, Math.round(2 * Theming.paddingMultiplier))
                }

                // Hover + click tracker. Sits on top so hover spans the whole PFP.
                MouseArea {
                    id: pfpMA

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MatusFaceService.pickImage()
                }
            }

            // Username title
            MatusText {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: MatusSystemService.username
                size: Theming.fontSizeDisplay
                weight: MatusText.Weight.DemiBold
            }

            // Uptime + distro subtitle
            MatusText {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: "Uptime: " + MatusSystemService.uptimeString + " • " + MatusSystemService.distroName
                color: Theming.surfaceVariantOn
                size: Theming.fontSizeSmall
            }
        }
    }
}

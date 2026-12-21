pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Shared wallpaper thumbnail card for Local and installed Wallpaper Engine grids.
Item {
    id: root

    property string mediaPath: ""
    property string titleText: ""
    property bool isCurrent: false
    property bool isSelected: false
    property bool isBlocked: false
    property bool showTypeBadge: false
    property string typeBadgeIcon: "animation"
    property bool typeBadgeError: false
    property bool showBrokenIcon: false
    property real cascadeT: 1.0
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    signal activated

    opacity: root.cascadeT
    scale: root.cascadeT
    transform: Translate {
        y: (1.0 - root.cascadeT) * Math.round(17 * Theming.paddingMultiplier)
    }

    GridView.onReused: {
        nameAnim.reset()
        swatchAnim.reset()
    }

    Rectangle {
        id: thumb

        anchors.fill: parent
        radius: Theming.radiusMd
        color: root.effTone.well
        opacity: root.isBlocked ? Theming.opacityDisabled : 1.0
        scale: root.cascadeT > 0.99 ? ((thumbMouse.pressed && !root.isBlocked) ? 0.98 : (thumbHover.hovered && !root.isBlocked ? 1.02 : 1.0)) : 1.0
        z: thumbHover.hovered ? 1 : 0

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        MaterialLoadingIndicator {
            anchors.centerIn: parent
            implicitSize: Math.min(thumb.width, thumb.height) - Theming.spacingMd
            loading: root.showBrokenIcon ? thumbImage.status === Image.Loading : thumbImage.status !== Image.Ready
            visible: loading
        }

        ClippingRectangle {
            id: thumbClip

            anchors.fill: parent
            radius: thumb.radius
            color: "transparent"

            MatusWallVisual {
                id: thumbImage

                anchors.fill: parent
                path: root.mediaPath
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "broken_image"
                color: root.effTone.onVariant
                font.pixelSize: Theming.iconSizeLg
                visible: root.showBrokenIcon && thumbImage.status === Image.Error
            }

            // Media type badge (GIF/video/scene)
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: Theming.spacingSm
                width: Math.round(Theming.iconCircleSize * 0.75)
                height: width
                radius: width / 2
                color: root.typeBadgeError ? Theming.errorContainer : Theming.withAlpha(root.effTone.pill, MatusConfig.appearance.layerTransparency)
                visible: root.showTypeBadge

                MatusIcon {
                    anchors.centerIn: parent
                    text: root.typeBadgeIcon
                    color: root.typeBadgeError ? Theming.errorContainerOn : root.effTone.pillOn
                    font.pixelSize: Theming.iconSizeSm
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theming.surfaceOn
                opacity: thumbHover.hovered && !root.isBlocked ? Theming.opacityHover : 0.0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusRipple {
                id: cardRipple

                anchors.fill: parent
                cornerRadius: thumb.radius
                rippleColor: root.effTone.accOn
            }
        }

        // Active / selected highlight ring
        Rectangle {
            anchors.fill: parent
            radius: thumb.radius
            color: "transparent"
            border.width: root.isCurrent ? Math.round(3 * Theming.paddingMultiplier) : Math.max(1, Math.round(2 * Theming.paddingMultiplier))
            border.color: root.isCurrent ? root.effTone.acc : Theming.withAlpha(root.effTone.acc, Theming.opacityHint)
            visible: root.isCurrent || root.isSelected
            z: 2
        }

        // Active wallpaper checkmark badge
        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Theming.spacingSm
            width: Math.round(Theming.iconCircleSize * 0.75)
            height: width
            radius: width / 2
            color: root.effTone.acc
            visible: root.isCurrent
            z: 2

            MatusIcon {
                anchors.centerIn: parent
                text: "check"
                color: root.effTone.accOn
                font.pixelSize: Theming.iconSizeSm
            }
        }

        // Hover-enabled click sink keeps the delivery agent's hoveredLeafItemFound true (gotchas §14)
        MouseArea {
            id: thumbMouse

            anchors.fill: parent
            hoverEnabled: true
            onPressed: function (mouse) {
                if (!root.isBlocked)
                    cardRipple.triggerRipple(mouse.x, mouse.y)
            }
            onClicked: {
                if (!root.isBlocked) {
                    MatusSoundService.playUi("ui-nav")
                    root.activated()
                }
            }
        }

        // Passive card-level hover
        HoverHandler {
            id: thumbHover

            cursorShape: root.isBlocked ? Qt.ForbiddenCursor : Qt.PointingHandCursor
            onHoveredChanged: {
                if (thumbHover.hovered) {
                    nameAnim.reset()
                    nameAnim.start()
                    if (root.isCurrent)
                        MatusMatugenService.ensureSourceColors()
                } else {
                    nameAnim.reset()
                }
            }
        }

        // Hover filename pill
        Rectangle {
            id: namePill

            readonly property real _maxNameWidth: Math.max(0, root.width - (root.isCurrent ? Math.round(Theming.iconCircleSize * 0.75) + Theming.spacingSm : 0) - 2 * Theming.spacingSm)

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: Theming.spacingSm
            width: Math.min(nameText.implicitWidth + 2 * Theming.spacing, _maxNameWidth)
            implicitHeight: nameText.implicitHeight + 2 * Theming.spacingSm
            radius: height / 2
            color: Theming.withAlpha(root.effTone.pill, MatusConfig.appearance.layerTransparency)
            opacity: 0.0
            visible: opacity > 0.01

            MatusText {
                id: nameText

                anchors.fill: parent
                anchors.leftMargin: Theming.spacing
                anchors.rightMargin: Theming.spacing
                text: root.titleText
                color: root.effTone.pillOn
                elide: Text.ElideMiddle
                size: Theming.fontSizeSmaller
            }

            FadeAnim {
                id: nameAnim

                target: namePill
                delayBase: 120
            }
        }

        // Hover source color swatch dock
        Rectangle {
            id: swatchDock

            readonly property bool _show: thumbHover.hovered && root.isCurrent && MatusMatugenService.sourceColors.length > 0

            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.margins: Theming.spacingSm
            implicitWidth: swatchRow.implicitWidth + 2 * Theming.spacing
            implicitHeight: swatchRow.implicitHeight + 2 * Theming.spacing
            radius: height / 2
            color: Theming.withAlpha(root.effTone.pill, MatusConfig.appearance.layerTransparency)
            opacity: 0.0
            visible: opacity > 0.01

            on_ShowChanged: {
                if (swatchDock._show) {
                    swatchAnim.reset()
                    swatchAnim.start()
                } else {
                    swatchAnim.reset()
                }
            }

            Row {
                id: swatchRow

                anchors.centerIn: parent
                spacing: Theming.spacing

                Repeater {
                    model: MatusMatugenService.sourceColors.length

                    delegate: Item {
                        id: swatchSlot

                        required property int index

                        readonly property bool _active: MatusMatugenService.sourceIndex === swatchSlot.index
                        readonly property var _colors: MatusMatugenService.sourceSwatchFor(swatchSlot.index)

                        width: Math.round(30 * Theming.paddingMultiplier)
                        height: width

                        MatusColorSwatch {
                            anchors.fill: parent
                            colors: swatchSlot._colors
                            opacity: swatchSlot._active || swatchMa.containsMouse ? 1.0 : Theming.opacityHint
                            scale: swatchMa.containsMouse ? 1.15 : 1.0

                            Behavior on scale {
                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }
                        }

                        MouseArea {
                            id: swatchMa

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                MatusSoundService.playUi("ui-click")
                                MatusMatugenService.setSourceIndex(swatchSlot.index)
                            }
                        }
                    }
                }
            }

            FadeAnim {
                id: swatchAnim

                target: swatchDock
                delayBase: 120
            }
        }
    }
}

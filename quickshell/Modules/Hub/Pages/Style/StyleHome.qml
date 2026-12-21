pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

HubPageBase {
    id: root

    // Viewport dimensions for responsive hero sizing
    readonly property real _availableH: root.flickable ? root.flickable.height : 540
    readonly property real _availableW: root.flickable ? root.flickable.width : 800
    readonly property real _cardWidth: {
        if (heroCol.width > 0)
            return heroCol.width
        if (root.flickable && root.flickable.width > 0)
            return Math.max(0, root.flickable.width - Math.round(12 * Theming.paddingMultiplier))
        return root._availableW > 0 ? root._availableW : 800
    }
    readonly property real _max16x9Height: Math.round(_cardWidth * 9 / 16)

    title: "Style & Theming"

    // Adaptive hero stack:
    // Wallpaper visual (compact widescreen) + Horizontally oriented source color picker
    ColumnLayout {
        id: heroCol

        width: parent ? parent.width : 0
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Wallpaper Visual (adaptive widescreen preview, capped at 16:9)
        ClippingRectangle {
            id: wallVisualCard

            Layout.fillWidth: true
            Layout.preferredHeight: {
                var maxH = root._max16x9Height
                var baseH = Math.min(Math.round(210 * Theming.paddingMultiplier), maxH)
                var scaledH = Math.round(root._availableH * 0.48)
                return Math.max(baseH, Math.min(scaledH, maxH))
            }
            Layout.minimumHeight: Math.min(Math.round(170 * Theming.paddingMultiplier), root._max16x9Height)
            Layout.maximumHeight: root._max16x9Height

            radius: Math.round(20 * Theming.radiusMultiplier)
            color: root.tone ? root.tone.row : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

            MatusWallVisual {
                id: wallVisual

                anchors.fill: parent
                visible: MatusConfig.wallpaper.enabled
                opacity: MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                poster: true
                decodeSize: Qt.size(Math.round(Math.max(width, 1) * Screen.devicePixelRatio), Math.round(Math.max(height, 1) * Screen.devicePixelRatio))
                path: MatusConfig.wallpaper.enabled ? (MatusWallpaperService.currentPath || MatusWallpaperService.defaultPath()) : ""
                scale: previewHover.hovered && visible ? 1.02 : 1.0

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }
            }

            // Disabled placeholder centered inside the card
            Column {
                anchors.centerIn: parent
                visible: !MatusConfig.wallpaper.enabled
                opacity: !MatusConfig.wallpaper.enabled ? 1.0 : 0.0
                spacing: Theming.spacingMd

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }

                MaterialWatermark {
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Wallpaper manager is disabled"
                    color: root.tone ? root.tone.on : Theming.surfaceVariantOn
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }
            }

            // Hover dimming overlay
            Rectangle {
                anchors.fill: parent
                color: Theming.scrim
                opacity: (previewHover.hovered && MatusConfig.wallpaper.enabled) ? 0.35 : 0.0
                radius: wallVisualCard.radius

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Change Wallpaper button on hover
            MatusButton {
                id: changeWpFAB

                anchors.centerIn: parent
                text: "Change wallpaper"
                iconName: "wallpaper"
                active: true
                customColor: root.tone ? root.tone.acc : Theming.primary
                customTextColor: root.tone ? root.tone.accOn : Theming.primaryOn
                enabled: MatusConfig.wallpaper.enabled && !MatusGamemodeService.isLocked("wallpaper")
                opacity: (previewHover.hovered && enabled) ? 1.0 : 0.0
                visible: opacity > 0.01
                scale: visible ? 1.0 : 0.9
                onClicked: root.hubState.openWallpaperPicker()

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }

            HoverHandler {
                id: previewHover

                cursorShape: (MatusConfig.wallpaper.enabled && !MatusGamemodeService.isLocked("wallpaper")) ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                enabled: MatusConfig.wallpaper.enabled && !MatusGamemodeService.isLocked("wallpaper")
                onTapped: root.hubState.openWallpaperPicker()
            }
        }

        // Horizontally Oriented Source Color Picker (Dynamic) or Theme Palette Strip (Custom)
        Item {
            id: sourceColorHost

            readonly property bool _customMode: Theming.isCustomSource
            readonly property bool pickerEnabled: !_customMode && MatusConfig.wallpaper.enabled
            readonly property var _customColors: {
                const bg = root.tone ? root.tone.bg : Theming.primaryContainer
                const candidates = [Theming.primary, Theming.secondary, Theming.tertiary, Theming.surface, Theming.surfaceContainerHigh, Theming.error]
                const picked = []
                for (let i = 0; i < candidates.length && picked.length < 4; i++) {
                    const c = candidates[i]
                    if (Qt.colorEqual(c, bg))
                        continue
                    let dup = false
                    for (let j = 0; j < picked.length; j++) {
                        if (Qt.colorEqual(picked[j], c)) {
                            dup = true
                            break
                        }
                    }
                    if (!dup)
                        picked.push(c)
                }
                return picked
            }
            readonly property real _spacing: Theming.spacingSm
            readonly property int _count: _customMode ? _customColors.length : Math.max(1, MatusMatugenService.sourceColors.length)
            readonly property real _totalGaps: Math.max(0, _count - 1) * _spacing
            readonly property real _availW: width - _totalGaps
            readonly property real _equalW: _count > 0 ? (_availW / _count) : _availW
            readonly property real _inactiveW: Math.round(_availW * 0.18)
            readonly property real _activeW: _count > 1 ? (_availW - (_count - 1) * _inactiveW) : _availW

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(54 * Theming.paddingMultiplier)
            opacity: (_customMode || pickerEnabled) ? 1.0 : Theming.opacityDisabled

            Component.onCompleted: MatusMatugenService.ensureSourceColors()

            Row {
                id: sourceRow

                anchors.fill: parent
                visible: sourceColorHost._customMode || MatusMatugenService.sourceColors.length > 0
                spacing: sourceColorHost._spacing

                Repeater {
                    model: sourceColorHost._customMode ? sourceColorHost._customColors.length : MatusMatugenService.sourceColors.length

                    Rectangle {
                        id: srcCard

                        required property int index

                        readonly property bool active: !sourceColorHost._customMode && MatusMatugenService.sourceIndex === index
                        readonly property color sourceColor: sourceColorHost._customMode ? sourceColorHost._customColors[index] : (MatusMatugenService.sourceColors[index] || "transparent")

                        width: sourceColorHost._customMode ? sourceColorHost._equalW : (active ? sourceColorHost._activeW : sourceColorHost._inactiveW)
                        height: sourceRow.height
                        radius: Math.round((sourceColorHost._customMode ? 16 : (active ? 20 : 14)) * Theming.radiusMultiplier)
                        color: srcCard.sourceColor

                        Behavior on width {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        Behavior on radius {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        // Subtle hover overlay when inactive (dynamic mode only)
                        Rectangle {
                            anchors.fill: parent
                            color: Theming.scrim
                            radius: srcCard.radius
                            opacity: (!sourceColorHost._customMode && cardHover.hovered && !srcCard.active) ? 0.12 : 0.0

                            Behavior on opacity {
                                MatusAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }

                        // Checkmark circle badge centered inside the active rectangle (dynamic mode only)
                        Rectangle {
                            id: checkCircle

                            anchors.centerIn: parent
                            width: Math.round(28 * Theming.paddingMultiplier)
                            height: width
                            radius: width / 2
                            color: root.tone ? root.tone.bg : Theming.primaryContainer
                            visible: srcCard.active
                            opacity: srcCard.active ? 1.0 : 0.0
                            scale: srcCard.active ? 1.0 : 0.5

                            Behavior on opacity {
                                MatusAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }

                            Behavior on scale {
                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }

                            MatusIcon {
                                anchors.centerIn: parent
                                text: "check"
                                font.pixelSize: Theming.iconSize
                                color: root.tone ? root.tone.on : Theming.primaryContainerOn
                            }
                        }

                        HoverHandler {
                            id: cardHover

                            enabled: sourceColorHost.pickerEnabled
                            cursorShape: sourceColorHost.pickerEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }

                        TapHandler {
                            enabled: sourceColorHost.pickerEnabled && MatusMatugenService.sourceColors[srcCard.index] !== undefined
                            onTapped: MatusMatugenService.setSourceIndex(srcCard.index)
                        }
                    }
                }
            }

            MatusSpinner {
                anchors.centerIn: parent
                running: sourceColorHost.pickerEnabled && !MatusMatugenService.sourceColorsSettled && MatusMatugenService.sourceColors.length === 0
                visible: running
            }

            MaterialWatermark {
                anchors.centerIn: parent
                visible: !sourceColorHost._customMode && MatusMatugenService.sourceColors.length === 0 && (MatusMatugenService.sourceColorsSettled || !sourceColorHost.pickerEnabled)
            }
        }
    }

    // Spacer between hero section and the section list
    Item {
        implicitHeight: Math.round(12 * Theming.spacingMultiplier)
    }

    // Wallpaper & Theming Section
    HubSectionHeader {
        first: true
        text: "Wallpaper & Theming"
    }

    // Wallpaper Settings Card
    HubNavRow {
        tone: root.tone
        iconName: "wallpaper"
        title: "Wallpaper Settings"
        subtitle: "Manage wallpapers, parallax and transitions"
        onClicked: root.hubState.openSubPage("style/wallpaper")
    }

    HubNavRow {
        id: themeSettingsRow

        tone: root.tone
        iconName: "palette"
        title: "Theme Settings"
        subtitle: "Configure theme mode and color schemes"
        onClicked: root.hubState.openSubPage("style/theme")
    }

    // Style & Appearance Section
    HubSectionHeader {
        first: false
        text: "Style & Appearance"
    }

    // Style & Appearance Card
    HubNavRow {
        tone: root.tone
        iconName: "palette"
        title: "Appearance Settings"
        subtitle: "Customise appearance, scaling and animations"
        onClicked: root.hubState.openSubPage("style/appearance")
    }
}

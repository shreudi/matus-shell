pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

ColumnLayout {
    id: root

    property var tone: null
    property bool _expanded: false
    readonly property color _toneAcc: root.tone ? root.tone.acc : Theming.primary
    readonly property color _toneAccOn: root.tone ? root.tone.accOn : Theming.primaryOn
    readonly property color _toneOn: root.tone ? root.tone.on : Theming.surfaceOn
    readonly property color _toneOnVariant: root.tone ? root.tone.onVariant : Theming.surfaceVariantOn
    readonly property color _toneWell: root.tone ? root.tone.well : Theming.surfaceContainerHigh
    readonly property var _pack: MatusIconThemeService.current
    readonly property var _showcaseItems: root._pack?.showcase ?? []
    readonly property var _allThemes: MatusIconThemeService.themes ?? []
    readonly property var _visibleThemes: root._expanded ? root._allThemes : root._allThemes.slice(0, 6)
    readonly property bool _canExpand: root._allThemes.length > 6

    Layout.fillWidth: true
    spacing: Math.round(2 * Theming.spacingMultiplier)

    Component.onCompleted: MatusIconThemeService.load()

    HubSectionHeader {
        first: false
        text: "Icon Themes"
    }

    // Matugen-gated status banner when GTK & Qt icon sync is not managed
    MatusConnectedRect {
        visible: !MatusIconThemeService.matugenManaged
        connected: false
        standaloneRadius: Theming.radiusLg
        tone: root.tone
        Layout.fillWidth: true
        implicitHeight: bannerRow.implicitHeight + Math.round(28 * Theming.paddingMultiplier)

        RowLayout {
            id: bannerRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(14 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignVCenter
                restShape: MaterialShape.Shape.Cookie6Sided
                iconName: "info"
                iconSize: Theming.iconSizeSm
                padding: Math.round(11 * Theming.paddingMultiplier)
                containerColor: root._toneAcc
                iconColor: root._toneAccOn
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "GTK & Qt icon sync requires Matus's matugen config"
                    color: root._toneOn
                    size: Math.round(14 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                    wrapMode: Text.WordWrap
                }

                MatusText {
                    Layout.fillWidth: true
                    text: "Shell icons still apply live. Enable matugen template management to sync GTK and Qt apps."
                    color: root._toneOnVariant
                    size: Math.round(12 * Theming.fontMultiplier)
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                radius: height / 2
                color: root._toneWell
                implicitWidth: setupBadgeRow.implicitWidth + Math.round(16 * Theming.paddingMultiplier)
                implicitHeight: Math.round(28 * Theming.paddingMultiplier)

                RowLayout {
                    id: setupBadgeRow

                    anchors.centerIn: parent
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: "terminal"
                        color: root._toneOn
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                    }

                    MatusText {
                        text: "matus setup"
                        color: root._toneOn
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        font.family: Theming.fontFamilyMono
                    }
                }
            }
        }
    }

    // Small spacer after status banner when visible
    Item {
        visible: !MatusIconThemeService.matugenManaged
        implicitHeight: Math.round(6 * Theming.spacingMultiplier)
    }

    // Hero showcase card for the active icon pack
    MatusConnectedRect {
        id: heroCard

        tone: root.tone
        first: true
        Layout.fillWidth: true
        implicitHeight: heroCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

        ColumnLayout {
            id: heroCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(16 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            // Active pack metadata and actions
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(12 * Theming.spacingMultiplier)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * Theming.spacingMultiplier)

                    MatusText {
                        Layout.fillWidth: true
                        text: root._pack?.name ?? (MatusIconThemeService.loading ? "Scanning icon packs…" : (MatusIconThemeService.activeTheme || "System default"))
                        color: root._toneOn
                        size: Math.round(17 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root._pack?.comment || (root._pack ? "Installed icon theme (" + root._pack.id + ")" : (MatusIconThemeService.matugenManaged ? "Applies across Matushell, GTK and Qt apps" : "Applies live to Matushell"))
                        color: root._toneOnVariant
                        size: Math.round(12 * Theming.fontMultiplier)
                        elide: Text.ElideRight
                    }
                }

                // Icon count pill
                Rectangle {
                    visible: (root._pack?.count ?? 0) > 0
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: countText.implicitWidth + Math.round(18 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(28 * Theming.paddingMultiplier)
                    radius: height / 2
                    color: root._toneWell

                    MatusText {
                        id: countText

                        anchors.centerIn: parent
                        text: (root._pack?.count ?? 0) + " icons"
                        color: root._toneOn
                        size: Math.round(12 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        font.features: ({
                                "tnum": 1
                            })
                    }
                }

                // Conditional reset button when a custom pack is configured
                MatusButton {
                    visible: MatusIconThemeService.configuredTheme !== ""
                    Layout.alignment: Qt.AlignVCenter
                    size: MatusButton.Size.XS
                    tone: root.tone
                    text: "Reset"
                    textAlignment: Qt.AlignHCenter
                    enabled: !MatusIconThemeService.loading
                    onClicked: MatusIconThemeService.reset()
                }

                // Rescan icon packs button
                MatusIconButton {
                    Layout.alignment: Qt.AlignVCenter
                    tone: root.tone
                    iconName: "refresh"
                    buttonSize: Math.round(32 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    spinning: MatusIconThemeService.loading
                    clickable: !MatusIconThemeService.loading
                    onClicked: MatusIconThemeService.refresh()
                }
            }

            // 8-slot live app icon preview strip
            RowLayout {
                id: showcaseStrip

                visible: root._showcaseItems.length > 0
                Layout.fillWidth: true
                spacing: Math.round(8 * Theming.spacingMultiplier)

                Repeater {
                    model: root._showcaseItems

                    Item {
                        id: showcaseTile

                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        implicitHeight: pad.implicitHeight + Math.round(6 * Theming.spacingMultiplier) + labelText.implicitHeight

                        Rectangle {
                            id: pad

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            implicitHeight: Math.round(68 * Theming.paddingMultiplier)
                            radius: Math.round(16 * Theming.radiusMultiplier)
                            color: slotHover.hovered ? Theming.withAlpha(root._toneAcc, Theming.opacityHover) : root._toneWell

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }

                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Math.round((pad.height - height) / 2) + (slotHover.hovered ? Math.round(-3 * Theming.paddingMultiplier) : 0)
                                width: Math.max(Math.round(28 * Theming.paddingMultiplier), Math.min(Math.round(44 * Theming.paddingMultiplier), pad.width - Math.round(16 * Theming.paddingMultiplier)))
                                height: width
                                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                                fillMode: Image.PreserveAspectFit
                                source: "file://" + showcaseTile.modelData.path
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                scale: slotHover.hovered ? 1.08 : 1.0

                                Behavior on y {
                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }

                                Behavior on scale {
                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }
                            }
                        }

                        MatusText {
                            id: labelText

                            anchors.top: pad.bottom
                            anchors.topMargin: Math.round(6 * Theming.spacingMultiplier)
                            anchors.left: parent.left
                            anchors.right: parent.right
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: showcaseTile.modelData.label ?? ""
                            color: slotHover.hovered ? root._toneOn : root._toneOnVariant
                            size: Math.round(11 * Theming.fontMultiplier)
                            weight: slotHover.hovered ? MatusText.Weight.Medium : MatusText.Weight.Regular

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }

                        HoverHandler {
                            id: slotHover
                        }
                    }
                }
            }
        }
    }

    // Icon packs list header with expand/collapse toggle
    MatusConnectedRect {
        tone: root.tone
        Layout.fillWidth: true
        implicitHeight: sectionRow.implicitHeight + Math.round(24 * Theming.paddingMultiplier)

        RowLayout {
            id: sectionRow

            anchors.fill: parent
            anchors.leftMargin: Math.round(18 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
            anchors.topMargin: Math.round(12 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(12 * Theming.spacingMultiplier)

            MatusIcon {
                Layout.alignment: Qt.AlignVCenter
                text: "apps"
                color: root._toneAcc
                font.pixelSize: Theming.iconSize
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(1 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "Icon packs list"
                    color: root._toneOn
                    size: Math.round(15 * Theming.fontMultiplier)
                    weight: MatusText.Weight.DemiBold
                }

                MatusText {
                    Layout.fillWidth: true
                    text: MatusIconThemeService.matugenManaged ? "Applies live to Matushell, GTK and Qt; open apps may keep old icons until restart" : "Applies live to Matushell"
                    color: root._toneOnVariant
                    size: Math.round(12 * Theming.fontMultiplier)
                    wrapMode: Text.WordWrap
                }
            }

            // Expand / collapse pack grid button
            MatusButton {
                visible: root._canExpand
                Layout.alignment: Qt.AlignVCenter
                size: MatusButton.Size.XS
                tone: root.tone
                iconName: root._expanded ? "expand_less" : "expand_more"
                text: root._expanded ? "Show less" : ("All " + root._allThemes.length)
                onClicked: root._expanded = !root._expanded
            }
        }
    }

    // 3-column expandable icon pack grid
    MatusConnectedRect {
        tone: root.tone
        last: true
        Layout.fillWidth: true
        implicitHeight: (root._allThemes.length > 0 ? packGrid.implicitHeight : emptyState.implicitHeight) + Math.round(24 * Theming.paddingMultiplier)

        GridLayout {
            id: packGrid

            visible: root._allThemes.length > 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(12 * Theming.paddingMultiplier)
            columns: 3
            columnSpacing: Math.round(8 * Theming.spacingMultiplier)
            rowSpacing: Math.round(8 * Theming.spacingMultiplier)

            Repeater {
                model: root._visibleThemes

                IconPackCard {
                    required property var modelData

                    Layout.fillWidth: true
                    tone: root.tone
                    theme: modelData
                    active: modelData.id === MatusIconThemeService.activeTheme
                    onClicked: MatusIconThemeService.apply(modelData.id)
                }
            }
        }

        // Loading / empty state inside the grid card
        Item {
            id: emptyState

            visible: root._allThemes.length === 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: Math.round(72 * Theming.paddingMultiplier)

            MatusSpinner {
                anchors.centerIn: parent
                running: MatusIconThemeService.loading && root._allThemes.length === 0
                visible: running
            }

            MatusText {
                anchors.centerIn: parent
                visible: !MatusIconThemeService.loading && root._allThemes.length === 0
                text: "No icon packs found"
                color: root._toneOnVariant
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
            }
        }
    }

    // Inline icon pack card reusing GridTile for M3E hover lift, ripple, and morphing corners
    component IconPackCard: GridTile {
        id: packCard

        required property var theme

        readonly property var _samples: (packCard.theme.samples ?? []).slice(0, 4)
        readonly property real _pad: Math.round(12 * Theming.paddingMultiplier)
        readonly property real _gap: Math.round(6 * Theming.spacingMultiplier)
        readonly property real _wellSize: Math.max(Math.round(28 * Theming.paddingMultiplier), Math.min(Math.round(42 * Theming.paddingMultiplier), Math.floor((packCard.width - packCard._pad * 2 - packCard._gap * 3) / 4)))
        readonly property real _iconPx: Math.max(Math.round(20 * Theming.paddingMultiplier), packCard._wellSize - Math.round(10 * Theming.paddingMultiplier))
        readonly property color _toneWell: packCard.effTone ? packCard.effTone.well : Theming.surfaceContainerHigh
        readonly property color _toneBg: packCard.effTone ? packCard.effTone.bg : Theming.secondaryContainer
        readonly property color _toneOn: packCard.effTone ? packCard.effTone.on : Theming.surfaceOn
        readonly property color _toneActiveOn: packCard.effTone ? packCard.effTone.on : Theming.secondaryContainerOn
        readonly property color _toneOnVariant: packCard.effTone ? packCard.effTone.onVariant : Theming.surfaceVariantOn
        readonly property color _toneAcc: packCard.effTone ? packCard.effTone.acc : Theming.primary
        readonly property color _toneAccOn: packCard.effTone ? packCard.effTone.accOn : Theming.primaryOn

        implicitHeight: packCol.implicitHeight + packCard._pad * 2
        customColor: packCard._toneWell
        customActiveColor: packCard._toneBg

        ColumnLayout {
            id: packCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: packCard._pad
            spacing: Math.round(10 * Theming.spacingMultiplier)

            // Up to 4 sample icons from this pack
            RowLayout {
                Layout.fillWidth: true
                spacing: packCard._gap

                Repeater {
                    model: packCard._samples

                    Rectangle {
                        id: sampleWell

                        required property string modelData

                        Layout.preferredWidth: packCard._wellSize
                        Layout.preferredHeight: packCard._wellSize
                        radius: Math.round(11 * Theming.radiusMultiplier)
                        color: packCard.active ? Theming.withAlpha(Theming.surface, 0.85) : Theming.surface

                        Image {
                            anchors.centerIn: parent
                            width: packCard._iconPx
                            height: packCard._iconPx
                            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                            fillMode: Image.PreserveAspectFit
                            source: "file://" + sampleWell.modelData
                            asynchronous: true
                            smooth: true
                            mipmap: true
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            // Pack name, icon count, and active check badge
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * Theming.spacingMultiplier)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(1 * Theming.spacingMultiplier)

                    MatusText {
                        Layout.fillWidth: true
                        text: packCard.theme.name ?? packCard.theme.id ?? ""
                        color: packCard.active ? packCard._toneActiveOn : packCard._toneOn
                        size: Math.round(13 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: (packCard.theme.count ?? 0) + " icons"
                        color: packCard.active ? packCard._toneActiveOn : packCard._toneOnVariant
                        size: Math.round(11 * Theming.fontMultiplier)
                        opacity: packCard.active ? 0.85 : 0.75
                        elide: Text.ElideRight
                        font.features: ({
                                "tnum": 1
                            })

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }

                // Active pack check badge
                Rectangle {
                    visible: packCard.active
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: Math.round(22 * Theming.paddingMultiplier)
                    Layout.preferredHeight: Math.round(22 * Theming.paddingMultiplier)
                    radius: width / 2
                    color: packCard._toneAcc

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "check"
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                        color: packCard._toneAccOn
                    }
                }
            }
        }
    }
}

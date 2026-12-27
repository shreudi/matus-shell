pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Permanent hero preview card displaying the active cursor theme name, size, and up to 8 shape tiles.
MatusConnectedRect {
    id: root

    property var tone: null
    property var activeTheme: null
    property string themeId: ""
    property int cursorSize: 24
    property bool hasOverrides: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property string _displayName: root.activeTheme?.name || root.themeId || "System default"
    readonly property var _shapeDefs: [
        {
            key: "default",
            label: "Pointer"
        },
        {
            key: "pointer",
            label: "Link"
        },
        {
            key: "text",
            label: "Text"
        },
        {
            key: "wait",
            label: "Wait"
        },
        {
            key: "move",
            label: "Move"
        },
        {
            key: "resize",
            label: "Resize"
        },
        {
            key: "crosshair",
            label: "Crosshair"
        },
        {
            key: "no",
            label: "Blocked"
        }
    ]
    readonly property var _availableShapes: {
        const shapes = root.activeTheme?.shapes ?? ({})
        const out = []
        for (let i = 0; i < root._shapeDefs.length; i++) {
            const def = root._shapeDefs[i]
            const path = shapes[def.key] || ""
            if (path !== "") {
                out.push({
                    key: def.key,
                    label: def.label,
                    path: path
                })
            }
        }
        return out
    }

    signal resetRequested

    implicitHeight: contentCol.implicitHeight + Math.round(36 * Theming.paddingMultiplier)
    color: root.effTone.row

    ColumnLayout {
        id: contentCol

        anchors.fill: parent
        anchors.margins: Math.round(18 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        // Hero header row with active cursor summary and reset button
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(12 * Theming.spacingMultiplier)

            MaterialShapeIcon {
                Layout.alignment: Qt.AlignVCenter
                restShape: MaterialShape.Shape.Cookie9Sided
                iconName: "arrow_selector_tool"
                iconSize: Theming.iconSize
                padding: Math.round(12 * Theming.paddingMultiplier)
                containerColor: root.effTone.acc
                iconColor: root.effTone.accOn
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * Theming.spacingMultiplier)

                MatusText {
                    Layout.fillWidth: true
                    text: "Your cursor, " + root.cursorSize + " px"
                    color: root.effTone.on
                    size: Math.round(20 * Theming.fontMultiplier)
                    weight: MatusText.Weight.Bold
                    axes: Theming.fontAxesBold
                    elide: Text.ElideRight
                }

                MatusText {
                    Layout.fillWidth: true
                    text: root._displayName
                    color: root.effTone.onVariant
                    size: Math.round(13 * Theming.fontMultiplier)
                    weight: MatusText.Weight.Medium
                    elide: Text.ElideRight
                }
            }

            MatusButton {
                Layout.alignment: Qt.AlignVCenter
                text: "Reset to defaults"
                iconName: "restart_alt"
                size: MatusButton.Size.XS
                tone: root.effTone
                enabled: root.hasOverrides
                opacity: root.hasOverrides ? 1 : Theming.opacityDisabled
                onClicked: root.resetRequested()
            }
        }

        // Row of up to 8 cursor shape preview tiles
        Flow {
            visible: root._availableShapes.length > 0
            Layout.fillWidth: true
            spacing: Math.round(8 * Theming.spacingMultiplier)

            Repeater {
                model: root._availableShapes

                Rectangle {
                    id: shapeTile

                    required property var modelData
                    readonly property real _previewPx: Math.round(32 * Theming.paddingMultiplier)

                    implicitWidth: Math.round(72 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(72 * Theming.paddingMultiplier)
                    radius: Math.round(16 * Theming.radiusMultiplier)
                    color: root.effTone.well

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        Image {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: shapeTile._previewPx
                            Layout.preferredHeight: shapeTile._previewPx
                            source: shapeTile.modelData.path ? ("file://" + shapeTile.modelData.path) : ""
                            sourceSize: Qt.size(Math.round(shapeTile._previewPx * Screen.devicePixelRatio), Math.round(shapeTile._previewPx * Screen.devicePixelRatio))
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: shapeTile.modelData.label
                            color: root.effTone.onVariant
                            size: Math.round(10 * Theming.fontMultiplier)
                            weight: MatusText.Weight.Medium
                        }
                    }
                }
            }
        }

        // Fallback hint when no PNG previews exist for the active theme
        Rectangle {
            visible: root._availableShapes.length === 0
            Layout.fillWidth: true
            implicitHeight: Math.round(56 * Theming.paddingMultiplier)
            radius: Math.round(16 * Theming.radiusMultiplier)
            color: root.effTone.well

            RowLayout {
                anchors.centerIn: parent
                spacing: Math.round(8 * Theming.spacingMultiplier)

                MatusIcon {
                    text: "preview"
                    color: root.effTone.onVariant
                    font.pixelSize: Theming.iconSizeSm
                }

                MatusText {
                    text: "Shape previews unavailable for this cursor theme"
                    color: root.effTone.onVariant
                    size: Math.round(12 * Theming.fontMultiplier)
                }
            }
        }
    }
}

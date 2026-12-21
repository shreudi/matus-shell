pragma ComponentBehavior: Bound

import "../QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Telemetry metric tile face with MaterialShape toggle, caption/title, and unit reading.
Item {
    id: root

    required property var tileState

    property real settledWidth: 0
    property real settledHeight: 0
    property real baseCellHeight: 56
    property bool isTallNarrow: false
    property bool editMode: false

    // State mapped from tileState contract (with safe null-guards for initial component evaluation)
    readonly property bool isInput: Boolean(tileState && (tileState.endpointType === "mic" || tileState.id === "mic"))
    readonly property bool live: Boolean(tileState && tileState.toggled)
    readonly property bool onPrimaryBackground: root.live && root.isTallNarrow
    readonly property bool enabledState: Boolean(tileState && tileState.available !== false)
    readonly property bool connecting: Boolean(tileState && tileState.connecting)
    readonly property string symbol: (tileState && tileState.icon) ? tileState.icon : "circle"
    readonly property string caption: (tileState && (tileState.caption || tileState.name)) ? (tileState.caption || tileState.name) : ""
    readonly property string title: (tileState && (tileState.title || tileState.statusText)) ? (tileState.title || tileState.statusText) : ""
    readonly property bool showPct: Boolean(tileState && tileState.heroUnit === "%")
    readonly property string digitsText: {
        if (root.connecting)
            return "···"
        if (tileState && tileState.heroValue && tileState.heroValue !== "")
            return String(tileState.heroValue)
        return "--"
    }

    readonly property color colAccent: isInput ? Theming.tertiary : Theming.primary
    readonly property color colAccentContainer: isInput ? Theming.tertiaryContainer : Theming.primaryContainer
    readonly property color colOnAccentContainer: isInput ? Theming.tertiaryContainerOn : Theming.primaryContainerOn
    readonly property color colOnAccent: isInput ? Theming.tertiaryOn : Theming.primaryOn

    readonly property string shapeRest: {
        if (!root.enabledState)
            return "Circle"
        if (root.connecting)
            return "SoftBurst"
        if (root.isInput)
            return root.live ? "Clover4Leaf" : "Circle"
        return root.live ? "Cookie9Sided" : "Circle"
    }
    readonly property string shapeHover: {
        if (!root.enabledState && !root.connecting)
            return "Circle"
        if (root.connecting)
            return "Sunny"
        if (root.isInput)
            return "Sunny"
        return "Cookie12Sided"
    }

    // Format (settled size) & live stage geometry
    readonly property real settledW: Math.max(1, (root.settledWidth > 0 ? root.settledWidth : width) - root.scaled(24))
    readonly property real settledH: Math.max(1, (root.settledHeight > 0 ? root.settledHeight : height) - root.scaled(24))
    readonly property real pad: root.scaled(12)

    readonly property string format: {
        const w = settledW, h = settledH
        if (w < root.scaled(100))
            return "narrow"
        if (w >= root.scaled(250) && w >= h * 2)
            return "wide"
        if (h >= w * 1.2)
            return "tall"
        return "compact"
    }

    readonly property var geometry: {
        const W = stage.width, H = stage.height
        const g = {}
        switch (format) {
        case "wide":
            {
                const size = Math.max(root.scaled(40), Math.min(root.scaled(84), Math.round(H * 0.72)))
                const digitsW = Math.round(Math.min(W * 0.46, H * 1.8))
                const colX = size + root.scaled(16)
                const nameH = root.scaled(44)
                g.shape = {
                    "x": 0,
                    "y": (H - size) / 2,
                    "size": size
                }
                g.digits = {
                    "x": W - digitsW,
                    "y": 0,
                    "w": digitsW,
                    "h": H,
                    "align": Text.AlignRight
                }
                g.name = {
                    "x": colX,
                    "y": (H - nameH) / 2,
                    "w": Math.max(0, W - colX - digitsW - root.scaled(12)),
                    "h": nameH,
                    "single": false,
                    "show": true
                }
                break
            }
        case "tall":
            {
                const size = Math.min(W, root.scaled(52))
                const nameH = root.scaled(36)
                g.shape = {
                    "x": 0,
                    "y": 0,
                    "size": size
                }
                g.digits = {
                    "x": 0,
                    "y": size + root.scaled(4),
                    "w": W,
                    "h": Math.max(0, H - size - root.scaled(4) - nameH - root.scaled(6)),
                    "align": Text.AlignLeft
                }
                g.name = {
                    "x": 0,
                    "y": H - nameH,
                    "w": W,
                    "h": nameH,
                    "single": false,
                    "show": true
                }
                break
            }
        case "narrow":
            {
                const size = Math.min(W, Math.round(H * 0.42), root.scaled(44))
                const gap = root.scaled(4)
                g.shape = {
                    "x": (W - size) / 2,
                    "y": 0,
                    "size": size
                }
                g.digits = {
                    "x": 0,
                    "y": size + gap,
                    "w": W,
                    "h": Math.max(0, H - size - gap),
                    "align": Text.AlignHCenter
                }
                g.name = {
                    "x": 0,
                    "y": 0,
                    "w": 0,
                    "h": 0,
                    "single": true,
                    "show": false
                }
                break
            }
        default:
            {
                // compact: 2x2, 2x3, 3x2 ...
                const nameH = root.scaled(18)
                const gap = root.scaled(6)
                const topH = Math.max(root.scaled(24), H - nameH - gap)
                const size = Math.min(topH, root.scaled(46))
                g.shape = {
                    "x": 0,
                    "y": 0,
                    "size": size
                }
                g.digits = {
                    "x": size + root.scaled(8),
                    "y": 0,
                    "w": Math.max(0, W - size - root.scaled(8)),
                    "h": topH,
                    "align": Text.AlignRight
                }
                g.name = {
                    "x": 0,
                    "y": topH + gap,
                    "w": W,
                    "h": nameH,
                    "single": true,
                    "show": true
                }
                break
            }
        }
        return g
    }

    signal shapeToggled

    function scaled(value) {
        return Resize.scaleForCell(value, root.baseCellHeight)
    }

    // Content stage laid out within inset
    Item {
        id: stage

        x: root.pad
        y: root.pad
        width: Math.max(1, root.width - root.pad * 2)
        height: Math.max(1, root.height - root.pad * 2)

        // Toggle button shape
        Item {
            id: shapeSlot

            readonly property bool pressed: shapeArea.pressed
            readonly property bool hovered: shapeHover.hovered

            x: root.geometry?.shape?.x ?? 0
            y: root.geometry?.shape?.y ?? 0
            width: root.geometry?.shape?.size ?? 0
            height: width

            MaterialShape {
                anchors.fill: parent
                shapeString: shapeSlot.hovered ? root.shapeHover : root.shapeRest
                color: root.live ? root.colAccentContainer : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                scale: shapeSlot.pressed ? 0.95 : (shapeSlot.hovered ? 1.02 : 1)

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: root.symbol
                    font.pixelSize: Math.round(parent.width * 0.5)
                    fill: root.live ? 1 : 0
                    color: root.live ? root.colOnAccentContainer : Theming.surfaceVariantOn

                    Behavior on fill {
                        NumberAnimation {
                            duration: MatusMotion.durationDefaultEffects
                        }
                    }

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }

            HoverHandler {
                id: shapeHover

                enabled: !root.editMode
            }

            MouseArea {
                id: shapeArea

                anchors.fill: parent
                enabled: !root.editMode
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shapeToggled()
            }
        }

        // Telemetry reading
        Item {
            id: digitsBox

            property real boldness: root.live ? 1 : 0

            readonly property var digitAxes: ({
                    "wght": Math.round(560 + 200 * boldness),
                    "wdth": Math.round(30 + 10 * boldness),
                    "ROND": 100
                })

            readonly property real digitW: Math.max(0.3, digitMetrics.advanceWidth / 100)
            readonly property real pctRatio: 0.34
            readonly property real px: Math.round(Math.max(root.scaled(12), Math.min(height * 0.92, width / (root.digitsText.length * digitW + (root.showPct ? pctRatio * 0.62 : 0)))))

            x: root.geometry?.digits?.x ?? 0
            y: root.geometry?.digits?.y ?? 0
            width: root.geometry?.digits?.w ?? 0
            height: root.geometry?.digits?.h ?? 0

            Behavior on boldness {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            TextMetrics {
                id: digitMetrics

                text: "0"
                font.family: Theming.fontFamily
                font.pixelSize: 100
                font.variableAxes: digitsBox.digitAxes
            }

            Row {
                id: digitsRow

                spacing: 1
                anchors.verticalCenter: parent.verticalCenter
                x: (root.geometry?.digits?.align ?? Text.AlignRight) === Text.AlignRight ? parent.width - width : ((root.geometry?.digits?.align ?? Text.AlignRight) === Text.AlignHCenter ? (parent.width - width) / 2 : 0)

                MatusText {
                    id: digitsText

                    text: root.digitsText
                    size: digitsBox.px
                    axes: digitsBox.digitAxes
                    color: root.onPrimaryBackground ? root.colOnAccent : (root.live ? Theming.surfaceOn : Theming.surfaceVariantOn)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                Item {
                    visible: root.showPct
                    width: pctText.implicitWidth
                    height: digitsText.implicitHeight

                    MatusText {
                        id: pctText

                        anchors.top: parent.top
                        anchors.topMargin: Math.round(digitsBox.px * 0.18)
                        text: "%"
                        size: Math.max(root.scaled(9), Math.round(digitsBox.px * digitsBox.pctRatio))
                        weight: MatusText.Weight.Bold
                        color: root.onPrimaryBackground ? root.colOnAccent : (root.live ? root.colAccent : Theming.surfaceVariantOn)

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }
            }
        }

        // Caption + title block
        Item {
            id: nameBlock

            readonly property bool single: root.geometry?.name?.single ?? false

            visible: root.geometry?.name?.show ?? false
            x: root.geometry?.name?.x ?? 0
            y: root.geometry?.name?.y ?? 0
            width: root.geometry?.name?.w ?? 0
            height: root.geometry?.name?.h ?? 0

            MatusText {
                id: captionText

                visible: !nameBlock.single
                width: parent.width
                text: root.caption
                size: Math.round(root.scaled(11) * Theming.fontMultiplier)
                weight: MatusText.Weight.Bold
                color: root.onPrimaryBackground ? Theming.transparentize(root.colOnAccent, 0.28) : Theming.surfaceVariantOn
                elide: Text.ElideRight
            }

            MatusText {
                id: deviceText

                y: nameBlock.single ? (parent.height - height) / 2 : captionText.height
                width: nameBlock.single ? Math.max(0, parent.width - chevron.width - root.scaled(2)) : parent.width
                text: nameBlock.single && !root.live ? root.caption : root.title
                size: nameBlock.single ? Math.round(root.scaled(12) * Theming.fontMultiplier) : Math.round(root.scaled(root.format === "wide" ? 16 : 13) * Theming.fontMultiplier)
                weight: nameBlock.single ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                color: root.onPrimaryBackground ? root.colOnAccent : Theming.surfaceOn
                elide: Text.ElideRight
            }

            MatusIcon {
                id: chevron

                visible: nameBlock.single
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "unfold_more"
                font.pixelSize: Math.round(root.scaled(16) * Theming.fontMultiplier)
                color: root.onPrimaryBackground ? root.colOnAccent : (root.live ? root.colAccent : Theming.surfaceVariantOn)
            }
        }
    }
}

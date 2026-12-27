pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// 4-stat connected hardware capability strip for the selected monitor.
RowLayout {
    id: root

    property var tone: null
    property var monitor: null
    property bool connectTop: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("devices")
    readonly property var _sharpest: {
        const modes = root.monitor?.modes ?? []
        if (modes.length === 0)
            return root.monitor ? (root.monitor.w + " × " + root.monitor.h) : "—"
        return modes[0].w + " × " + modes[0].h
    }
    readonly property string _fastestHz: {
        const modes = root.monitor?.modes ?? []
        if (modes.length === 0)
            return root.monitor ? (Math.round(root.monitor.hz) + " Hz") : "—"
        let maxHz = 0
        for (let i = 0; i < modes.length; i++) {
            if (modes[i].hz > maxHz)
                maxHz = modes[i].hz
        }
        return Math.round(maxHz) + " Hz"
    }
    readonly property string _vrrLabel: (root.monitor?.canSync ?? false) ? "Supported" : "Unavailable"
    readonly property string _colorLabel: {
        if (!root.monitor)
            return "SDR"
        if (root.monitor.canHdr && root.monitor.canWide)
            return "HDR · BT.2020"
        if (root.monitor.canHdr)
            return "HDR"
        if (root.monitor.canWide)
            return "Wide colour"
        return "SDR"
    }

    readonly property var _items: [
        {
            icon: "aspect_ratio",
            label: "Sharpest",
            value: root._sharpest,
            capable: true,
            shape: MaterialShape.Shape.Cookie4Sided
        },
        {
            icon: "speed",
            label: "Fastest",
            value: root._fastestHz,
            capable: true,
            shape: MaterialShape.Shape.Cookie6Sided
        },
        {
            icon: "sync",
            label: "Adaptive Sync",
            value: root._vrrLabel,
            capable: root.monitor?.canSync ?? false,
            shape: MaterialShape.Shape.Clover4Leaf
        },
        {
            icon: "hdr_on",
            label: "Colour range",
            value: root._colorLabel,
            capable: (root.monitor?.canHdr ?? false) || (root.monitor?.canWide ?? false),
            shape: MaterialShape.Shape.Cookie9Sided
        }
    ]

    spacing: Math.round(2 * Theming.spacingMultiplier)

    Repeater {
        model: root._items

        Rectangle {
            id: card

            required property var modelData
            required property int index

            readonly property bool isFirst: index === 0
            readonly property bool isLast: index === root._items.length - 1

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: row.implicitHeight + Math.round(24 * Theming.paddingMultiplier)
            topLeftRadius: root.connectTop ? Theming.radiusSm : (card.isFirst ? Theming.radiusLg : Theming.radiusSm)
            bottomLeftRadius: card.isFirst ? Theming.radiusLg : Theming.radiusSm
            topRightRadius: root.connectTop ? Theming.radiusSm : (card.isLast ? Theming.radiusLg : Theming.radiusSm)
            bottomRightRadius: card.isLast ? Theming.radiusLg : Theming.radiusSm
            color: root.effTone.row

            RowLayout {
                id: row

                anchors.fill: parent
                anchors.leftMargin: Math.round(14 * Theming.paddingMultiplier)
                anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
                anchors.topMargin: Math.round(12 * Theming.paddingMultiplier)
                anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                MaterialShapeIcon {
                    Layout.alignment: Qt.AlignVCenter
                    restShape: card.modelData.capable ? card.modelData.shape : MaterialShape.Shape.Circle
                    iconName: card.modelData.icon
                    iconSize: Math.round(16 * Theming.fontMultiplier)
                    padding: Math.round(8 * Theming.paddingMultiplier)
                    containerColor: card.modelData.capable ? Theming.withAlpha(root.effTone.acc, 0.14) : root.effTone.well
                    iconColor: card.modelData.capable ? root.effTone.acc : root.effTone.onVariant
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(1 * Theming.spacingMultiplier)

                    MatusText {
                        Layout.fillWidth: true
                        text: card.modelData.value
                        color: root.effTone.on
                        size: Math.round(13 * Theming.fontMultiplier)
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: card.modelData.label
                        color: root.effTone.onVariant
                        size: Math.round(11 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

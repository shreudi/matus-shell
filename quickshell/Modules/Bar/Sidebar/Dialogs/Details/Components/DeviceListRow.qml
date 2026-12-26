pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual

// Shared base for CC device-list rows; row MouseArea sits at z: -1 so trailing icons get clicks.
MatusConnectedRect {
    id: root

    property bool active: false
    property bool busy: false
    property bool interactive: true
    property string iconText: ""
    property string title: ""
    property string subtitle: ""
    // Extra inline spans rendered after the built-in subtitle text
    default property alias subtitleSpans: subtitleRow.data
    property alias trailingChildren: trailingSlot.data

    readonly property bool _hubStyled: root.effTone !== null
    readonly property color activeBgColor: {
        if (!root.effTone)
            return Theming.primaryContainer
        const s = Qt.color(root.effTone.row)
        const a = Qt.color(root.effTone.acc)
        return Qt.rgba(0.84 * s.r + 0.16 * a.r, 0.84 * s.g + 0.16 * a.g, 0.84 * s.b + 0.16 * a.b, isNaN(s.a) ? 1.0 : s.a)
    }
    readonly property color activeFgColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
    readonly property color inactiveFgColor: root.effTone ? root.effTone.on : Theming.surfaceOn
    readonly property color mutedFgColor: root.effTone ? root.effTone.onVariant : Theming.surfaceVariantOn
    readonly property color accentColor: root.effTone ? root.effTone.acc : Theming.primary
    readonly property color accentOnColor: root.effTone ? root.effTone.accOn : Theming.primaryOn

    signal clicked

    width: parent ? parent.width : 0
    height: root._hubStyled ? (root.subtitle !== "" ? Theming.rowHeightTall : Theming.rowHeight) : 50 * Theming.paddingMultiplier
    isPressed: root.interactive && rowArea.containsPress
    color: root.active ? root.activeBgColor : (root.effTone ? root.effTone.row : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency))
    scale: (root.interactive && root.enabled) ? (root.isPressed ? 0.97 : (rowArea.containsMouse ? 1.008 : 1.0)) : 1.0
    z: (root.interactive && root.enabled && (rowArea.containsMouse || root.isPressed)) ? 1 : 0
    transformOrigin: Item.Center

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

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root._hubStyled ? Theming.spacingLg : Theming.spacingMd
        anchors.rightMargin: root._hubStyled ? Theming.spacingLg : Theming.spacingMd
        spacing: root._hubStyled ? Theming.spacingMd : Theming.spacingSm
        z: 1

        // Hub mode: expressive morphing MaterialShape icon badge matching MatusRowLayout
        Item {
            visible: root.iconText !== "" && root._hubStyled
            Layout.preferredWidth: Theming.iconCircleSize
            Layout.preferredHeight: Theming.iconCircleSize
            Layout.alignment: Qt.AlignVCenter

            MaterialShape {
                anchors.fill: parent
                shape: root.active ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Circle
                color: root.active ? root.accentColor : root.effTone.well

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: root.iconText
                fill: root.active ? 1.0 : 0.0
                color: root.active ? root.accentOnColor : root.mutedFgColor
                font.pixelSize: Math.round(19 * Theming.fontMultiplier)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Sidebar mode: compact bare glyph
        MatusIcon {
            visible: root.iconText !== "" && !root._hubStyled
            text: root.iconText
            color: root.active ? root.activeFgColor : root.inactiveFgColor
            font.pixelSize: Theming.iconSize
            Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root._hubStyled ? Math.round(2 * Theming.spacingMultiplier) : 0

            MatusText {
                visible: root.title !== ""
                text: root.title
                color: root.active ? root.activeFgColor : root.inactiveFgColor
                size: root._hubStyled ? Theming.fontSizeSmall : Theming.fontSizeNormal
                weight: root.active ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Row {
                id: subtitleRow

                spacing: Theming.spacing

                MatusText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    color: (root.busy || (root._hubStyled && root.active)) ? root.accentColor : (root.active ? root.activeFgColor : root.mutedFgColor)
                    size: root._hubStyled ? Theming.fontSizeSmallie : Theming.fontSizeSmall
                    weight: (root._hubStyled && root.active) ? MatusText.Weight.Medium : MatusText.Weight.Regular
                }
            }
        }

        RowLayout {
            id: trailingSlot

            Layout.alignment: Qt.AlignVCenter
            spacing: root._hubStyled ? Math.round(8 * Theming.spacingMultiplier) : Theming.spacingSm

            MaterialLoadingIndicator {
                visible: root.busy
                loading: root.busy
                implicitSize: 26
                Layout.alignment: Qt.AlignVCenter
            }

            // Hub mode: check badge sized to match trailing action buttons
            Item {
                visible: root.active && !root.busy && root._hubStyled
                Layout.preferredWidth: Math.round(36 * Theming.paddingMultiplier)
                Layout.preferredHeight: Math.round(36 * Theming.paddingMultiplier)
                Layout.alignment: Qt.AlignVCenter

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Shape.Clover4Leaf
                    color: root.accentColor

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MatusIcon {
                    anchors.centerIn: parent
                    text: "check"
                    color: root.accentOnColor
                    font.pixelSize: Math.round(18 * Theming.fontMultiplier)
                    font.bold: true

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }

            // Sidebar mode: compact check icon
            MatusIcon {
                visible: root.active && !root.busy && !root._hubStyled
                text: "check_circle"
                color: root.activeFgColor
                font.pixelSize: Theming.iconSizeSm
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    // Hover overlay (primary/accent on hover)
    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        visible: rowArea.containsMouse
        color: Theming.withAlpha(root.active ? (root._hubStyled ? root.accentColor : root.activeFgColor) : root.accentColor, Theming.opacityHover)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Click ripple
    MatusRipple {
        id: ripple

        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        clip: true
        enabled: root.interactive
    }

    // Row click handling sits behind the content (z: -1)
    MouseArea {
        id: rowArea

        z: -1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.interactive
        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: function (mouse) {
            mouse.accepted = true
            root.clicked()
        }
    }
}

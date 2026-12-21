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

    signal clicked

    width: parent ? parent.width : 0
    height: 50 * Theming.paddingMultiplier
    isPressed: root.interactive && rowArea.containsPress
    color: root.active ? Theming.primaryContainer : Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
    scale: (root.interactive && root.enabled) ? (root.isPressed ? 0.96 : (rowArea.containsMouse ? 1.01 : 1.0)) : 1.0
    z: (root.interactive && root.enabled && (rowArea.containsMouse || root.isPressed)) ? 1 : 0
    transformOrigin: Item.Center

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theming.spacingMd
        anchors.rightMargin: Theming.spacingMd
        spacing: Theming.spacingSm
        z: 1

        MatusIcon {
            visible: root.iconText !== ""
            text: root.iconText
            color: root.active ? Theming.primaryContainerOn : Theming.surfaceOn
            font.pixelSize: Theming.iconSize
            Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            MatusText {
                visible: root.title !== ""
                text: root.title
                color: root.active ? Theming.primaryContainerOn : Theming.surfaceOn
                size: Theming.fontSizeNormal
                weight: root.active ? MatusText.Weight.Medium : MatusText.Weight.Regular
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Row {
                id: subtitleRow

                spacing: Theming.spacing

                MatusText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    color: root.busy ? Theming.primary : (root.active ? Theming.primaryContainerOn : Theming.surfaceVariantOn)
                    size: Theming.fontSizeSmall
                }
            }
        }

        RowLayout {
            id: trailingSlot

            Layout.alignment: Qt.AlignVCenter
            spacing: Theming.spacingSm

            MaterialLoadingIndicator {
                visible: root.busy
                loading: root.busy
                implicitSize: 26
                Layout.alignment: Qt.AlignVCenter
            }

            MatusIcon {
                visible: root.active && !root.busy
                text: "check_circle"
                color: Theming.primaryContainerOn
                font.pixelSize: Theming.iconSizeSm
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    // Hover overlay (primary on inactive, primaryContainerOn on active)
    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        visible: rowArea.containsMouse
        color: Theming.withAlpha(root.active ? Theming.primaryContainerOn : Theming.primary, Theming.opacityHover)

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

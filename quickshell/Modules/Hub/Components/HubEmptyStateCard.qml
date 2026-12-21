pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Visual

// Standalone empty-state card with icon badge, hint, and primary CTA for Hub entry lists
MatusConnectedRect {
    id: root

    property string iconName: "widgets"
    property string title: ""
    property string hint: ""
    property string buttonText: ""

    signal ctaClicked

    // Content-driven height + even padding: a fixed height overflows
    // (badge/button touching the edges) whenever multipliers scale up
    implicitHeight: emptyCol.implicitHeight + Math.round(64 * Theming.paddingMultiplier)
    connected: false
    standaloneRadius: Theming.radiusLg

    Column {
        id: emptyCol

        anchors.centerIn: parent
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Icon badge
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(56 * Theming.paddingMultiplier)
            height: width
            radius: width / 2
            color: root.effTone ? root.effTone.bg : Theming.primaryContainer

            MatusIcon {
                anchors.centerIn: parent
                text: root.iconName
                color: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                font.pixelSize: Math.round(26 * Theming.fontMultiplier)
            }
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.title
            size: Theming.fontSizeLarge
            weight: MatusText.Weight.DemiBold
            color: root.effTone ? root.effTone.on : Theming.surfaceOn
        }

        MatusText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, root.width - Math.round(64 * Theming.paddingMultiplier))
            text: root.hint
            size: Theming.fontSizeSmall
            color: root.effTone ? Theming.withAlpha(root.effTone.on, Theming.opacityHint) : Theming.withAlpha(Theming.surfaceVariantOn, Theming.opacityHint)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1
            height: Math.round(4 * Theming.paddingMultiplier)
        }

        // Primary next action — active fill so it reads as the one CTA
        MatusButton {
            anchors.horizontalCenter: parent.horizontalCenter
            size: MatusButton.Size.M
            active: true
            text: root.buttonText
            iconName: "add"
            onClicked: root.ctaClicked()
        }
    }
}

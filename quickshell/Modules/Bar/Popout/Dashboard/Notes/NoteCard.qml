pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual

// Sticky-note card supporting Grid and List modes with drag-to-reorder
Rectangle {
    id: card

    property var note: null
    property string viewMode: "grid"
    property bool dragging: false
    property bool deleting: false
    readonly property bool isList: viewMode === "list"

    readonly property bool hasBody: note !== null && note.body !== ""

    readonly property bool tinted: note !== null && note.color !== ""

    readonly property color tintColor: tinted ? Qt.color(note.color) : Theming.primary

    readonly property real stateOpacity: dragging ? 0 : cardMa.containsPress ? Theming.opacityPress : hover.hovered ? Theming.opacityHover : 0

    property bool copied: false

    readonly property string cleanSnippet: {
        if (!note || !note.body)
            return ""
        return note.body.slice(0, 200).replace(/^#+\s+/gm, "").replace(/^[\*\-\+]\s*/gm, "• ").replace(/^\d+[\.\)]\s*/gm, "").replace(/\*\*([^*]+)\*\*/g, "$1").replace(/\*([^*]+)\*/g, "$1").replace(/~~([^~]+)~~/g, "$1").replace(/`([^`]+)`/g, "$1").replace(/\[([^\]]+)\]\([^)]+\)/g, "$1").trim()
    }

    signal openRequested(string id)
    signal pinRequested(string id)
    signal copyRequested(string id)
    signal removeRequested(string id)
    // Drag grip events: scene position of the cursor, plus the grab offset inside the card (press only)
    signal gripPressed(real sceneX, real sceneY, real grabX, real grabY)
    signal gripMoved(real sceneX, real sceneY)
    signal gripReleased
    signal gripCanceled

    function copyNoteContent() {
        if (!card.note)
            return
        const title = (card.note.title && card.note.title !== "Untitled") ? card.note.title.trim() : ""
        const body = (card.note.body || "").trim()
        const full = title.length > 0 ? (body.length > 0 ? title + "\n\n" + body : title) : body
        if (full.length > 0) {
            Quickshell.clipboardText = full
            card.copied = true
            copyFeedbackTimer.restart()
        }
        card.copyRequested(card.note.id)
    }

    radius: Theming.radiusLg
    clip: true
    scale: dragging ? 1.04 : (cardMa.containsPress ? 0.97 : 1.0)
    color: deleting ? Theming.withAlpha(Theming.errorContainer, 0.85) : (dragging ? Theming.withAlpha(Theming.primaryContainer, 0.9) : (tinted ? Theming.withAlpha(tintColor, (note && note.pinned) ? 0.28 : 0.18) : Theming.withAlpha((note && note.pinned) ? Theming.surfaceContainerHighest : Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)))

    Timer {
        id: copyFeedbackTimer

        interval: 1500
        onTriggered: card.copied = false
    }

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Hover/press state layer
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theming.withAlpha(Theming.surfaceOn, card.stateOpacity)

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    MatusRipple {
        id: cardRipple

        anchors.fill: parent
        cornerRadius: card.radius
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        id: cardMa

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
        onClicked: card.openRequested(card.note ? card.note.id : "")
    }

    // Grid mode layout (fixed-height tile)
    ColumnLayout {
        visible: !card.isList
        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingSm

        // Header: title + pin toggle
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(gridTitleText.implicitHeight, gridPinBtn.height)

            MatusText {
                id: gridTitleText

                anchors.left: parent.left
                anchors.right: gridPinBtn.left
                anchors.rightMargin: Theming.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                text: (card.note && card.note.title && card.note.title.trim() !== "") ? card.note.title : "Untitled"
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                renderType: Text.QtRendering
                elide: Text.ElideRight
            }

            MatusIconButton {
                id: gridPinBtn

                readonly property bool isPinned: card.note && card.note.pinned

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Math.round(22 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeSm
                iconName: "push_pin"
                active: isPinned
                iconFill: isPinned ? 1 : 0
                leapOnActiveHover: true
                bgColor: isPinned ? (hovered ? Theming.primaryContainer : "transparent") : "transparent"
                iconColor: isPinned ? (hovered ? Theming.primaryContainerOn : Theming.primary) : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                hoverColor: Theming.primaryContainer
                hoverIconColor: Theming.primaryContainerOn
                onClicked: card.pinRequested(card.note ? card.note.id : "")
            }
        }

        // Body snippet preview (fills the tile so the footer hugs the bottom)
        MatusText {
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: card.cleanSnippet
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            size: Theming.fontSizeSmallie
            renderType: Text.QtRendering
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: 3
            lineHeight: 1.2
            verticalAlignment: Text.AlignTop
        }

        // Footer: date pill left, hover-revealed actions right
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(22 * Theming.paddingMultiplier)

            // Date pill
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: gridDateRow.implicitWidth + Theming.spacingSm * 2
                implicitHeight: Math.round(20 * Theming.paddingMultiplier)
                radius: Theming.radiusPill
                color: Theming.withAlpha(Theming.surfaceOn, 0.07)

                Row {
                    id: gridDateRow

                    anchors.centerIn: parent
                    spacing: Theming.spacingXs

                    MatusIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "schedule"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                    }

                    MatusText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.note ? Qt.formatDateTime(new Date(card.note.updatedAt), "d MMM, hh:mm") : ""
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeSmallest
                        weight: MatusText.Weight.Medium
                        renderType: Text.QtRendering
                    }
                }
            }

            // Actions: Copy + Drag grip + Delete (hover revealed)
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                opacity: hover.hovered || card.dragging ? 1.0 : Theming.opacityHint

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusIconButton {
                    readonly property bool isCopied: card.copied

                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: isCopied ? "check" : "content_copy"
                    active: isCopied
                    morphShape: restShape
                    engage: MatusIconButton.Engage.Morph
                    bgColor: isCopied ? (hovered ? Theming.withAlpha(Theming.primary, 0.18) : "transparent") : "transparent"
                    iconColor: isCopied ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    hoverColor: isCopied ? Theming.withAlpha(Theming.primary, 0.18) : Theming.withAlpha(Theming.surfaceOn, 0.12)
                    hoverIconColor: isCopied ? Theming.primary : Theming.surfaceOn
                    onClicked: card.copyNoteContent()
                }

                GripHandle {}

                MatusIconButton {
                    buttonSize: Math.round(22 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    iconName: "delete"
                    bgColor: "transparent"
                    iconColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    hoverColor: Theming.error
                    hoverIconColor: Theming.errorOn
                    rippleColor: Theming.error
                    onClicked: card.removeRequested(card.note ? card.note.id : "")
                }
            }
        }
    }

    // List mode layout (compact row)
    RowLayout {
        visible: card.isList
        anchors.fill: parent
        anchors.margins: Theming.spacingMd
        spacing: Theming.spacingSm

        MatusIconButton {
            readonly property bool isPinned: card.note && card.note.pinned

            Layout.alignment: Qt.AlignVCenter
            buttonSize: Math.round(22 * Theming.paddingMultiplier)
            iconSize: Theming.iconSizeSm
            iconName: "push_pin"
            active: isPinned
            iconFill: isPinned ? 1 : 0
            leapOnActiveHover: true
            bgColor: isPinned ? (hovered ? Theming.primaryContainer : "transparent") : "transparent"
            iconColor: isPinned ? (hovered ? Theming.primaryContainerOn : Theming.primary) : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            hoverColor: Theming.primaryContainer
            hoverIconColor: Theming.primaryContainerOn
            onClicked: card.pinRequested(card.note ? card.note.id : "")
        }

        // Title + snippet column (vertically centered)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Theming.spacingXs

            MatusText {
                Layout.fillWidth: true
                text: (card.note && card.note.title && card.note.title.trim() !== "") ? card.note.title : "Untitled"
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                renderType: Text.QtRendering
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            MatusText {
                Layout.fillWidth: true
                visible: card.hasBody
                text: card.cleanSnippet
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                size: Theming.fontSizeSmallie
                renderType: Text.QtRendering
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        // Date pill
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: listDateRow.implicitWidth + Theming.spacingSm * 2
            implicitHeight: Math.round(20 * Theming.paddingMultiplier)
            radius: Theming.radiusPill
            color: Theming.withAlpha(Theming.surfaceOn, 0.07)

            Row {
                id: listDateRow

                anchors.centerIn: parent
                spacing: Theming.spacingXs

                MatusIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "schedule"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    font.pixelSize: Math.round(12 * Theming.fontMultiplier)
                }

                MatusText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.note ? Qt.formatDateTime(new Date(card.note.updatedAt), "d MMM") : ""
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    size: Theming.fontSizeSmallest
                    weight: MatusText.Weight.Medium
                    renderType: Text.QtRendering
                }
            }
        }

        // Actions: Copy + Drag grip + Delete (hover revealed)
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            opacity: hover.hovered || card.dragging ? 1.0 : Theming.opacityHint

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIconButton {
                readonly property bool isCopied: card.copied

                buttonSize: Math.round(22 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeSm
                iconName: isCopied ? "check" : "content_copy"
                active: isCopied
                morphShape: restShape
                engage: MatusIconButton.Engage.Morph
                bgColor: isCopied ? (hovered ? Theming.withAlpha(Theming.primary, 0.18) : "transparent") : "transparent"
                iconColor: isCopied ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                hoverColor: isCopied ? Theming.withAlpha(Theming.primary, 0.18) : Theming.withAlpha(Theming.surfaceOn, 0.12)
                hoverIconColor: isCopied ? Theming.primary : Theming.surfaceOn
                onClicked: card.copyNoteContent()
            }

            GripHandle {}

            MatusIconButton {
                buttonSize: Math.round(22 * Theming.paddingMultiplier)
                iconSize: Theming.iconSizeSm
                iconName: "delete"
                bgColor: "transparent"
                iconColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                hoverColor: Theming.error
                hoverIconColor: Theming.errorOn
                rippleColor: Theming.error
                onClicked: card.removeRequested(card.note ? card.note.id : "")
            }
        }
    }

    // Drag grip handle
    component GripHandle: Item {
        implicitWidth: Math.round(22 * Theming.paddingMultiplier)
        implicitHeight: Math.round(22 * Theming.paddingMultiplier)

        Rectangle {
            anchors.fill: parent
            radius: Theming.radiusPill
            color: gripMouse.pressed || card.dragging ? Theming.withAlpha(Theming.primary, 0.2) : (gripMouse.containsMouse ? Theming.withAlpha(Theming.surfaceOn, 0.12) : "transparent")

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MatusIcon {
            anchors.centerIn: parent
            text: "drag_indicator"
            color: gripMouse.pressed || card.dragging ? Theming.primary : (gripMouse.containsMouse ? Theming.surfaceOn : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary))
            font.pixelSize: Theming.iconSizeSm

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MouseArea {
            id: gripMouse

            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            z: 2

            onPressed: mouse => {
                const scene = gripMouse.mapToItem(null, mouse.x, mouse.y)
                const grab = gripMouse.mapToItem(card, mouse.x, mouse.y)
                card.gripPressed(scene.x, scene.y, grab.x, grab.y)
            }

            onPositionChanged: mouse => {
                const scene = gripMouse.mapToItem(null, mouse.x, mouse.y)
                card.gripMoved(scene.x, scene.y)
            }

            onReleased: card.gripReleased()
            onCanceled: card.gripCanceled()
        }
    }
}

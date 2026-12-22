pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Inputs
import qs.Components.Visual

Item {
    id: root

    property var note: null
    property bool isEditing: false
    property bool seeding: false
    property bool dirty: false
    property string currentNoteId: ""
    property string localTitle: ""
    property string localBody: ""
    property string selectedColor: ""
    property bool localPinned: false
    property bool confirmDelete: false
    property bool copied: false
    readonly property bool tinted: selectedColor !== ""
    readonly property color accentColor: tinted ? Qt.color(selectedColor) : Theming.primary
    readonly property int swatchSize: Theming.iconCircleSize

    signal saved(string title, string body, string color)
    signal closeRequested(bool hasUnsaved)
    signal removeRequested
    signal pinRequested(string id)

    function markDirty() {
        if (!seeding) {
            root.dirty = true
            syncTimer.restart()
        }
    }

    function seed() {
        if (note === null)
            return
        seeding = true
        currentNoteId = note.id || ""
        localTitle = note.title || ""
        localBody = note.body || ""
        selectedColor = note.color || ""
        localPinned = note.pinned === true
        titleInput.text = localTitle
        bodyArea.text = localBody
        confirmDelete = false
        confirmDeleteTimer.stop()
        seeding = false
        root.dirty = false
        isEditing = (localTitle === "" && localBody === "")
        if (isEditing)
            Qt.callLater(() => bodyArea.forceActiveFocus())
        else
            Qt.callLater(() => bodyContainer.forceActiveFocus())
    }

    function syncNow() {
        syncTimer.stop()
        if (root.note) {
            root.localTitle = titleInput.text
            root.localBody = bodyArea.text
            MatusNotesService.updateNote(root.note.id, root.localTitle, root.localBody, root.selectedColor)
            root.dirty = false
        }
    }

    function handleBack() {
        syncNow()
        root.closeRequested(false)
    }

    function copyNoteContent() {
        syncNow()
        const title = (root.localTitle && root.localTitle.trim() !== "Untitled") ? root.localTitle.trim() : ""
        const body = (root.localBody || "").trim()
        const full = title.length > 0 ? (body.length > 0 ? title + "\n\n" + body : title) : body
        if (full.length > 0) {
            Quickshell.clipboardText = full
            root.copied = true
            copyFeedbackTimer.restart()
        }
    }

    function toggleEdit() {
        if (root.isEditing) {
            syncNow()
            root.isEditing = false
            Qt.callLater(() => bodyContainer.forceActiveFocus())
        } else {
            root.isEditing = true
            Qt.callLater(() => bodyArea.forceActiveFocus())
        }
    }

    function handleDelete() {
        if (!root.confirmDelete) {
            root.confirmDelete = true
            confirmDeleteTimer.restart()
        } else {
            confirmDeleteTimer.stop()
            root.confirmDelete = false
            root.removeRequested()
        }
    }

    onNoteChanged: {
        if (note === null) {
            root.currentNoteId = ""
            root.dirty = false
        } else if (note.id !== root.currentNoteId) {
            root.seed()
        }
    }
    onVisibleChanged: {
        if (visible)
            root.seed()
        else
            root.syncNow()
    }

    // Ctrl+I shortcut to toggle modes
    Keys.onPressed: event => {
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
            event.accepted = true
            root.toggleEdit()
        }
    }

    Timer {
        id: syncTimer

        interval: 600
        onTriggered: root.syncNow()
    }

    Timer {
        id: confirmDeleteTimer

        interval: 3000
        onTriggered: root.confirmDelete = false
    }

    Timer {
        id: copyFeedbackTimer

        interval: 1500
        onTriggered: root.copied = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theming.spacingMd

        // Editor header: back + title left, actions & swatches right
        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacing

            TintedIconButton {
                iconName: "arrow_back"
                onClicked: root.handleBack()
            }

            StyledTextInput {
                id: titleInput

                Layout.fillWidth: true
                placeholderText: "Note title…"
                fontAxes: Theming.fontAxesMedium
                onTextEdited: {
                    root.localTitle = text
                    root.markDirty()
                }
                onAccepted: {
                    root.isEditing = true
                    bodyArea.forceActiveFocus()
                }
                Keys.onPressed: event => {
                    if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
                        event.accepted = true
                        root.toggleEdit()
                    } else if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        root.handleBack()
                    }
                }
            }

            // View / Edit toggle
            TintedIconButton {
                iconName: root.isEditing ? "edit" : "visibility"
                active: root.isEditing
                onClicked: root.toggleEdit()
            }

            // Quick Copy
            TintedIconButton {
                iconName: root.copied ? "check" : "content_copy"
                active: root.copied
                onClicked: root.copyNoteContent()
            }

            // Pin toggle
            TintedIconButton {
                iconName: "push_pin"
                active: root.localPinned
                iconFill: root.localPinned ? 1 : 0
                onClicked: {
                    root.localPinned = !root.localPinned
                    if (root.note)
                        root.pinRequested(root.note.id)
                }
            }

            // Delete with 2-step confirmation
            TintedIconButton {
                iconName: root.confirmDelete ? "check" : "delete"
                active: root.confirmDelete
                bgColor: root.confirmDelete ? Theming.error : Theming.primaryContainer
                iconColor: root.confirmDelete ? Theming.errorOn : Theming.primaryContainerOn
                hoverColor: Theming.error
                hoverIconColor: Theming.errorOn
                onClicked: root.handleDelete()
            }

            // Color palette swatches
            Row {
                spacing: Theming.spacingSm

                Repeater {
                    model: MatusNotesService.notePalette

                    delegate: ColorSwatch {
                        required property int index
                        required property string modelData

                        swatchSize: root.swatchSize
                        swatchColor: modelData
                        selected: root.selectedColor === modelData
                        onPicked: {
                            root.selectedColor = modelData
                            root.markDirty()
                            root.syncNow()
                        }
                    }
                }
            }
        }

        // Body container: Transparent background with border on focus/editing
        Rectangle {
            id: bodyContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theming.radiusSm
            clip: true
            color: "transparent"
            border.color: (root.isEditing || bodyArea.activeFocus) ? (root.tinted ? root.accentColor : Theming.primary) : Theming.withAlpha(Theming.outlineVariant, 0.4)
            border.width: (root.isEditing || bodyArea.activeFocus) ? Math.max(1, Math.round(2 * Theming.paddingMultiplier)) : Math.max(1, Math.round(1 * Theming.paddingMultiplier))
            focus: !root.isEditing

            Keys.onPressed: event => {
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
                    event.accepted = true
                    root.toggleEdit()
                } else if (event.key === Qt.Key_Escape) {
                    event.accepted = true
                    root.handleBack()
                }
            }

            Behavior on border.color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            // View mode: Rendered Markdown (loaded only in view mode)
            Loader {
                anchors.fill: parent
                anchors.margins: Theming.spacingMd
                active: !root.isEditing
                visible: active
                opacity: visible ? 1.0 : 0.0

                sourceComponent: MarkdownNoteView {
                    rawText: root.localBody
                    accentColor: root.accentColor
                    hasCustomColor: root.tinted
                    onEditRequested: charIndex => {
                        root.isEditing = true
                        Qt.callLater(() => {
                            bodyArea.forceActiveFocus()
                            bodyArea.cursorPosition = Math.min(charIndex, bodyArea.length)
                        })
                    }
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Edit mode: Raw multiline text editor
            Flickable {
                id: bodyScroll

                function ensureCursorVisible() {
                    const cursor = bodyArea.cursorRectangle
                    if (contentY >= cursor.y)
                        contentY = cursor.y
                    else if (contentY + height <= cursor.y + cursor.height)
                        contentY = cursor.y + cursor.height - height
                }

                anchors.fill: parent
                anchors.margins: Theming.spacingMd
                visible: root.isEditing
                opacity: visible ? 1.0 : 0.0
                clip: true
                contentWidth: width
                contentHeight: bodyArea.height

                MatusTrackpadWheel {
                    flickable: bodyScroll
                }

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                TapHandler {
                    cursorShape: Qt.IBeamCursor
                    onTapped: bodyArea.forceActiveFocus()
                }

                TextEdit {
                    id: bodyArea

                    width: bodyScroll.width
                    height: Math.max(bodyScroll.height, implicitHeight)
                    color: Theming.surfaceOn
                    selectionColor: Theming.withAlpha(Theming.primary, 0.4)
                    selectedTextColor: Theming.surfaceOn
                    font.family: Theming.fontFamily
                    font.pixelSize: Theming.fontSizeSmall
                    font.variableAxes: Theming.fontAxesRegular
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    onCursorRectangleChanged: bodyScroll.ensureCursorVisible()
                    cursorDelegate: Rectangle {
                        visible: bodyArea.cursorVisible
                        color: root.accentColor
                        radius: Theming.radiusTrack
                        width: Math.max(1, Math.round(2 * Theming.paddingMultiplier))
                    }
                    Keys.onPressed: event => {
                        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
                            event.accepted = true
                            root.toggleEdit()
                        } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                            event.accepted = true
                            root.syncNow()
                            root.isEditing = false
                            Qt.callLater(() => bodyContainer.forceActiveFocus())
                        } else if (event.key === Qt.Key_Escape) {
                            event.accepted = true
                            root.syncNow()
                            root.isEditing = false
                            Qt.callLater(() => bodyContainer.forceActiveFocus())
                        }
                    }
                    onTextChanged: {
                        root.localBody = text
                        root.markDirty()
                    }

                    MatusText {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        visible: bodyArea.text === "" && !bodyArea.activeFocus
                        text: "Take a note… (Markdown supported)"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        size: Theming.fontSizeSmall
                    }
                }

                ScrollBar.vertical: MatusScrollBar {
                    flickable: bodyScroll
                }
            }
        }

        // Editor footer: last edited date left, mode status + shortcut hint right
        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacing

            // Left: Last edited timestamp
            RowLayout {
                spacing: Theming.spacingXs

                MatusIcon {
                    text: "schedule"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    font.pixelSize: Theming.iconSizeSm
                }

                MatusText {
                    text: root.note !== null ? Qt.formatDateTime(new Date(root.note.updatedAt), "d MMM, hh:mm") : ""
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeSmallie
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Right: Mode indicator next to shortcut hints
            RowLayout {
                spacing: Theming.spacingSm

                RowLayout {
                    spacing: Theming.spacingXs

                    MatusIcon {
                        text: root.isEditing ? "edit" : "visibility"
                        color: root.isEditing ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        font.pixelSize: Theming.iconSizeSm
                    }

                    MatusText {
                        text: root.isEditing ? "Editing" : "Viewing"
                        color: root.isEditing ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.Medium
                    }
                }

                MatusText {
                    text: "•"
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    size: Theming.fontSizeSmallie
                }

                RowLayout {
                    spacing: Theming.spacingXs

                    MatusIcon {
                        text: "keyboard"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeSm
                    }

                    MatusText {
                        text: "Ctrl+I to " + (root.isEditing ? "view" : "edit")
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        size: Theming.fontSizeSmallie
                    }
                }
            }
        }
    }

    component ColorSwatch: Item {
        id: swatchRoot

        property int swatchSize: 0
        property string swatchColor: ""
        property bool selected: false

        signal picked

        width: swatchSize
        height: swatchSize

        Rectangle {
            anchors.fill: parent
            radius: swatchRoot.swatchSize / 2
            color: swatchRoot.swatchColor === "" ? Theming.surfaceContainerHighest : swatchRoot.swatchColor
            border.width: swatchRoot.selected ? 2 : 1
            border.color: swatchRoot.selected ? Theming.primary : Theming.withAlpha(Theming.outlineVariant, 0.4)

            MatusIcon {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: swatchRoot.selected ? "check" : (swatchRoot.swatchColor === "" ? "close" : "")
                color: swatchRoot.swatchColor === "" ? Theming.surfaceOn : Qt.rgba(0, 0, 0, 0.6)
                font.pixelSize: Math.round(swatchRoot.swatchSize * 0.58)
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: swatchRoot.picked()
        }
    }
}

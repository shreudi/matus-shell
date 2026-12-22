pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Sticky notes and ideas widget (1x1, 1x2, 2x2; Material/Glass/Blur)
BackgroundWidgetRoot {
    id: root

    property string sizeMode: "2x2"
    property string style: "material"

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl

    property string mode: "list" // "list" | "edit"

    property string editingId: ""

    property string editingTitle: ""

    property string editingBody: ""

    property string editingColor: ""

    property bool isPinned: false

    property bool isNewNote: false

    property string selectedNoteId: ""

    // Newest note by updatedAt (1x2 hero; 1x1 fallback when nothing is pinned)
    readonly property var newestNote: {
        let best = null
        let bestTime = -1
        for (let i = 0; i < MatusNotesService.notes.length; i++) {
            const t = new Date(MatusNotesService.notes[i].updatedAt || 0).getTime()
            if (t > bestTime) {
                bestTime = t
                best = MatusNotesService.notes[i]
            }
        }
        return best
    }

    // 1x1 hero: first pinned note, else newest
    readonly property var heroNote: {
        const pinned = MatusNotesService.notes.find(n => n.pinned === true)
        return pinned || root.newestNote
    }

    // Single resolution point for every per-style visual difference.
    // Content views and parts below read only these tokens — never branch on style themselves.
    readonly property color onSurface: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property color dimColor: Theming.withAlpha(root.onSurface, Theming.opacitySecondary)

    readonly property color hintColor: Theming.withAlpha(root.onSurface, Theming.opacityHint)

    // Hairline card chrome — glass only
    readonly property real cardBorderWidth: root.isGlass ? 1 : 0

    readonly property color cardBorderColor: Theming.withAlpha(root.onSurface, 0.12)

    // Cookie accent badge (header + 1x2 tile)
    readonly property color badgeFill: root.isMaterial ? Theming.primary : Theming.primaryContainer

    readonly property color badgeInk: root.isMaterial ? Theming.primaryOn : Theming.primaryContainerOn

    // Note-tinted surface alphas per style
    readonly property real tintedCardAlpha: root.isMaterial ? 0.24 : 0.28

    readonly property real tintedItemAlpha: root.isMaterial ? 0.18 : (root.isBlur ? 0.22 : 0.25)

    readonly property real tintedSelectedAlpha: root.isMaterial ? 0.30 : (root.isBlur ? 0.35 : 0.38)

    readonly property real tintedEditorAlpha: root.isMaterial ? 0.18 : (root.isBlur ? 0.20 : 0.24)

    // Fills
    readonly property color plainCardFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.12) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.70))

    readonly property color sidebarFill: root.isBlur ? Theming.withAlpha("#ffffff", 0.08) : (root.isMaterial ? Theming.withAlpha(root.onSurface, 0.06) : Theming.withAlpha(Theming.surfaceContainer, 0.70))

    readonly property color editorFill: root.isBlur ? Theming.withAlpha("#ffffff", 0.10) : (root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : Theming.withAlpha(Theming.surfaceContainer, 0.80))

    readonly property color fieldFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.08) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.08) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.65))

    readonly property color fieldBorderColor: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.13) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.12) : Theming.withAlpha(root.onSurface, 0.10))

    // Controls
    readonly property color softButtonFill: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.10) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.16) : Theming.surfaceContainerHighest)

    readonly property color idleChipFill: root.isBlur ? Theming.withAlpha("#ffffff", 0.12) : Theming.withAlpha(root.onSurface, 0.08)

    readonly property color washHover: root.isMaterial ? Theming.withAlpha(root.onSurface, 0.16) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.20) : Theming.withAlpha(root.onSurface, 0.12))

    readonly property color emptySwatchFill: root.isBlur ? Theming.withAlpha("#ffffff", 0.20) : Theming.surfaceContainerHighest

    readonly property real cardSpacing: root.cellSpacing

    readonly property real singleWidth: root.cellWidth

    readonly property real cardHeight: root.cellHeight

    readonly property real doubleCardHeight: root.cellHeight2

    readonly property real cornerRadius: 26

    readonly property real snapWidth1: root.singleWidth

    readonly property real snapWidth2: root.cellWidth2

    readonly property real targetWidth: {
        switch (root._effectiveSizeMode) {
        case "1x1":
            return root.snapWidth1
        default:
            return root.snapWidth2
        }
    }

    readonly property real targetHeight: {
        switch (root._effectiveSizeMode) {
        case "1x1":
        case "1x2":
            return root.cardHeight
        default:
            return root.doubleCardHeight
        }
    }

    property real widgetWidth: targetWidth

    property real widgetHeight: targetHeight

    readonly property string _effectiveSizeMode: (root.mode === "edit" && root.sizeMode !== "2x2") ? "2x2" : root.sizeMode

    function openNewNote() {
        root.editingId = ""
        root.editingTitle = ""
        root.editingBody = ""
        root.editingColor = ""
        root.isPinned = false
        root.isNewNote = true
        root.mode = "edit"
    }

    function openNote(note) {
        if (!note)
            return
        root.editingId = note.id
        root.editingTitle = note.title
        root.editingBody = note.body
        root.editingColor = note.color || ""
        root.isPinned = note.pinned === true
        root.isNewNote = false
        root.selectedNoteId = note.id
        root.mode = "edit"
    }

    function saveAndBack() {
        const title = root.editingTitle.trim()
        const body = root.editingBody.trim()
        if (title.length === 0 && body.length === 0) {
            if (!root.isNewNote && root.editingId !== "")
                MatusNotesService.removeNote(root.editingId)
        } else {
            if (root.isNewNote) {
                const newId = MatusNotesService.addNote()
                MatusNotesService.updateNote(newId, title, body, root.editingColor)
                if (root.isPinned)
                    MatusNotesService.togglePin(newId)
                root.selectedNoteId = newId
            } else {
                MatusNotesService.updateNote(root.editingId, title, body, root.editingColor)
                const current = MatusNotesService.notes.find(n => n.id === root.editingId)
                if (current && (current.pinned === true) !== root.isPinned)
                    MatusNotesService.togglePin(root.editingId)
                root.selectedNoteId = root.editingId
            }
        }
        root.mode = "list"
    }

    function cleanSnippet(text) {
        if (!text)
            return ""
        const raw = text.slice(0, 200)
        return raw.replace(/^#+\s+/gm, "").replace(/^[\*\-\+]\s*/gm, "• ").replace(/^\d+[\.\)]\s*/gm, "").replace(/\*\*([^*]+)\*\*/g, "$1").replace(/\*([^*]+)\*/g, "$1").replace(/~~([^~]+)~~/g, "$1").replace(/`([^`]+)`/g, "$1").replace(/\[([^\]]+)\]\([^)]+\)/g, "$1").trim()
    }

    function displayText(note) {
        if (!note)
            return "Empty note"
        if (note.title && note.title !== "")
            return note.title
        if (note.body && note.body !== "")
            return cleanSnippet(note.body.split("\n")[0])
        return "Untitled note"
    }

    implicitWidth: widgetWidth
    implicitHeight: widgetHeight
    width: implicitWidth
    height: implicitHeight

    onModeChanged: {
        MatusState.desktopWidgetEditing = root.mode === "edit"
    }

    Component.onDestruction: {
        MatusState.desktopWidgetEditing = false
    }

    Behavior on widgetWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on widgetHeight {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    // Style backdrop: ambient wallpaper (glass), flat M3 surface (material) or live dither blur (blur)
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
    }

    // Shared size-mode content — each view keeps itself inside the corner radius.
    // No wrapper clip here: a clipping FBO rasterizes the whole widget at base size
    // and turns blurry when the canvas scale upscales it (see TodoWidget which stays crisp).
    Loader {
        anchors.fill: parent
        sourceComponent: {
            if (root._effectiveSizeMode === "1x1")
                return oneByOneContent
            if (root._effectiveSizeMode === "1x2")
                return oneByTwoContent
            return twoByTwoContent
        }
    }

    // Glass: ambient blurred wallpaper + tint + glare specular
    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.surfaceContainer

            // Ambient blurred wallpaper image source (sampled by MultiEffect)
            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(480, 240)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: false
            }

            // MultiEffect GPU ambient blur layer
            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blur: 1.0
                saturation: 0.25
                brightness: -0.20
                visible: root.wallpaperSource !== ""
                opacity: 0.65
            }

            // Dark ambient surface tint
            Rectangle {
                anchors.fill: parent
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
                radius: root.cornerRadius
            }

            // Glass glare specular gradient overlay
            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                border.width: 1
                border.color: Theming.withAlpha(Theming.primary, 0.18)
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha("#ffffff", 0.14)
                    }

                    GradientStop {
                        position: 0.4
                        color: Theming.withAlpha("#ffffff", 0.02)
                    }

                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha("#000000", 0.35)
                    }
                }
            }
        }
    }

    // Material: pure flat M3 surface, zero borders/glare
    Component {
        id: materialBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.primaryContainer
        }
    }

    // Blur: real-time bokeh dither blur aligned to the wallpaper under the widget
    Component {
        id: blurBackdrop

        MatusDitherBlur {
            anchors.fill: parent
            cornerRadius: root.cornerRadius
            canvasX: root.visualCanvasX
            canvasY: root.visualCanvasY
            screenWidth: root.screenWidth
            screenHeight: root.screenHeight
            visualScale: root.effectiveScale
        }
    }

    // 1x1 Mini Sticky Note Glance: pinned hero header + body preview
    Component {
        id: oneByOneContent

        Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Hero header strip (tinted by the note color)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    color: root.heroNote && root.heroNote.color !== "" ? Theming.mix(root.heroNote.color, Theming.primary, 0.6) : Theming.primary
                    topLeftRadius: root.cornerRadius
                    topRightRadius: root.cornerRadius

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 4

                        MatusIcon {
                            text: root.heroNote && root.heroNote.pinned ? "push_pin" : "sticky_note_2"
                            font.pixelSize: 14
                            fill: root.heroNote && root.heroNote.pinned ? 1 : 0
                            color: Theming.primaryOn
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: root.heroNote ? (root.heroNote.pinned ? "Pinned" : "Note") : "Notes"
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.DemiBold
                            color: Theming.primaryOn
                            elide: Text.ElideRight
                        }

                        MatusIcon {
                            text: "add"
                            font.pixelSize: 14
                            color: Theming.primaryOn
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openNewNote()
                    }
                }

                // Note Body Preview
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2

                        MatusText {
                            Layout.fillWidth: true
                            text: root.heroNote ? root.displayText(root.heroNote) : "No notes yet"
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                            color: root.onSurface
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        MatusText {
                            visible: root.heroNote !== null
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: root.heroNote && root.heroNote.body !== "" ? root.cleanSnippet(root.heroNote.body) : "Tap to edit note..."
                            size: Theming.fontSizeSmaller
                            color: root.dimColor
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            lineHeight: 1.15
                        }

                        MatusText {
                            visible: root.heroNote === null
                            Layout.fillWidth: true
                            text: "Tap + to write a quick note"
                            size: Theming.fontSizeSmaller
                            color: root.hintColor
                            wrapMode: Text.Wrap
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.heroNote)
                                root.openNote(root.heroNote)
                            else
                                root.openNewNote()
                        }
                    }
                }
            }
        }
    }

    // 1x2 Horizontal Glance: left badge/count/capture | right featured note card
    Component {
        id: oneByTwoContent

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // Left Action & Count Pill Pane
            ColumnLayout {
                Layout.preferredWidth: 76
                Layout.fillHeight: true
                spacing: 4

                Item {
                    implicitWidth: 34
                    implicitHeight: 34

                    MaterialShape {
                        anchors.fill: parent
                        shapeString: "Cookie9Sided"
                        color: root.badgeFill
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "sticky_note_2"
                        font.pixelSize: 18
                        color: root.badgeInk
                    }
                }

                MatusText {
                    text: MatusNotesService.notes.length + (MatusNotesService.notes.length === 1 ? " note" : " notes")
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    color: root.dimColor
                }

                Item {
                    Layout.fillHeight: true
                }

                MatusIconButton {
                    buttonSize: 28
                    iconSize: Theming.iconSizeSm
                    iconName: "add"
                    morphShape: MaterialShape.Shape.Cookie9Sided
                    bgColor: Theming.primary
                    iconColor: Theming.primaryOn
                    rippleColor: Theming.primaryOn
                    onClicked: root.openNewNote()
                }
            }

            // Right Featured Note Card
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: root.newestNote && root.newestNote.color !== "" ? Theming.withAlpha(root.newestNote.color, root.tintedCardAlpha) : root.plainCardFill
                border.width: root.cardBorderWidth
                border.color: root.cardBorderColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        MatusText {
                            Layout.fillWidth: true
                            text: root.newestNote ? root.displayText(root.newestNote) : "No notes yet"
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                            color: root.onSurface
                            elide: Text.ElideRight
                        }

                        MatusIcon {
                            visible: root.newestNote && root.newestNote.pinned
                            text: "push_pin"
                            font.pixelSize: 13
                            fill: 1
                            color: Theming.primary
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: root.newestNote ? (root.cleanSnippet(root.newestNote.body) || "No additional text") : "Click + on the left to write a new note."
                        size: Theming.fontSizeSmaller
                        color: root.dimColor
                        elide: Text.ElideRight
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        lineHeight: 1.15
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        MatusText {
                            text: root.newestNote ? Qt.formatDateTime(new Date(root.newestNote.updatedAt || Date.now()), "d MMM, hh:mm") : ""
                            size: Theming.fontSizeSmallest
                            color: root.hintColor
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        MatusIcon {
                            text: "edit"
                            font.pixelSize: 12
                            color: root.dimColor
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.newestNote)
                            root.openNote(root.newestNote)
                        else
                            root.openNewNote()
                    }
                }
            }
        }
    }

    // 2x2 Full Interactive Notes Deck: list stage <-> edit stage
    Component {
        id: twoByTwoContent

        Item {
            id: stageViewport

            // Deck stage machine: "list" <-> "edit", driven by root.mode.
            // Viewport handles margins and clips slide handoffs; stages slide ± shift within it
            readonly property real stageShift: 20

            anchors.fill: parent
            anchors.margins: 12
            clip: true
            state: root.mode

            states: [
                State {
                    name: "list"

                    PropertyChanges {
                        target: listStage

                        x: 0
                        opacity: 1.0
                        scale: 1.0
                        enabled: true
                    }

                    PropertyChanges {
                        target: editStage

                        x: stageViewport.stageShift
                        opacity: 0.0
                        scale: 0.95
                        enabled: false
                    }
                },
                State {
                    name: "edit"

                    PropertyChanges {
                        target: listStage

                        x: -stageViewport.stageShift
                        opacity: 0.0
                        scale: 0.95
                        enabled: false
                    }

                    PropertyChanges {
                        target: editStage

                        x: 0
                        opacity: 1.0
                        scale: 1.0
                        enabled: true
                    }
                }
            ]

            // Stage handoff: outgoing stage slides toward the incoming one (spatial), cross-fades (effects)
            transitions: Transition {
                MatusAnim {
                    properties: "x,scale"
                    type: MatusAnim.DefaultSpatial
                }

                MatusAnim {
                    properties: "opacity"
                    type: MatusAnim.DefaultEffects
                }
            }

            // List Stage
            Item {
                id: listStage

                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width
                visible: opacity > 0.01

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    // Header Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        NoteHeaderBadge {}

                        MatusText {
                            text: "Notes"
                            size: Theming.fontSizeLarge
                            weight: MatusText.Weight.Medium
                            color: root.onSurface
                        }

                        NoteCountBadge {
                            count: MatusNotesService.notes.length
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        MatusIconButton {
                            buttonSize: 32
                            iconSize: Theming.iconSizeSm
                            iconName: "add"
                            morphShape: MaterialShape.Shape.Cookie9Sided
                            bgColor: Theming.primary
                            iconColor: Theming.primaryOn
                            rippleColor: Theming.primaryOn
                            onClicked: root.openNewNote()
                        }
                    }

                    // Cards List View
                    ListView {
                        id: notesListView

                        visible: MatusNotesService.notes.length > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        layer.enabled: notesListView.visibleArea.heightRatio < 0.999
                        layer.smooth: true
                        layer.textureSize: Qt.size(Math.round(width * root.widgetScale), Math.round(height * root.widgetScale))
                        layer.effect: MatusFadeEffect {
                            view: notesListView
                        }
                        spacing: 6
                        model: ScriptModel {
                            objectProp: "id"
                            values: MatusNotesService.notes
                        }

                        delegate: NoteCardDelegate {
                            required property var modelData
                            required property int index

                            width: notesListView.width
                            noteData: modelData
                            onCardClicked: root.openNote(modelData)
                            onPinClicked: MatusNotesService.togglePin(modelData.id)
                            onDeleteClicked: MatusNotesService.removeNote(modelData.id)
                        }

                        ScrollBar.vertical: MatusScrollBar {
                            flickable: notesListView
                        }

                        MatusTrackpadWheel {
                            flickable: notesListView
                        }
                    }

                    // Empty State
                    ColumnLayout {
                        visible: MatusNotesService.notes.length === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignCenter
                        spacing: 6

                        MatusIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: "edit_note"
                            font.pixelSize: 38
                            color: Theming.withAlpha(root.onSurface, 0.28)
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No notes yet"
                            size: Theming.fontSizeNormal
                            weight: MatusText.Weight.Medium
                            color: Theming.withAlpha(root.onSurface, 0.50)
                        }

                        MatusText {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Tap + to create a note"
                            size: Theming.fontSizeSmallie
                            color: Theming.withAlpha(root.onSurface, 0.35)
                        }
                    }
                }
            }

            // Edit Stage
            Item {
                id: editStage

                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width
                visible: opacity > 0.01

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 6

                    // Header Bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        MatusIconButton {
                            buttonSize: 28
                            iconSize: Theming.iconSizeSm
                            iconName: "arrow_back"
                            bgColor: root.softButtonFill
                            iconColor: root.onSurface
                            onClicked: root.saveAndBack()
                        }

                        MatusText {
                            Layout.fillWidth: true
                            Layout.leftMargin: 2
                            text: root.isNewNote ? "New Note" : "Edit Note"
                            size: Theming.fontSizeNormal
                            weight: MatusText.Weight.Medium
                            color: root.onSurface
                        }

                        MatusIconButton {
                            buttonSize: 28
                            iconSize: Theming.iconSizeSm
                            iconName: "push_pin"
                            active: root.isPinned
                            iconFill: root.isPinned ? 1 : 0
                            bgColor: root.isPinned ? Theming.primary : "transparent"
                            hoverColor: root.isPinned ? Theming.primary : root.washHover
                            iconColor: root.isPinned ? Theming.primaryOn : root.dimColor
                            hoverIconColor: root.isPinned ? Theming.primaryOn : root.onSurface
                            onClicked: root.isPinned = !root.isPinned
                        }

                        MatusIconButton {
                            visible: !root.isNewNote
                            buttonSize: 28
                            iconSize: Theming.iconSizeSm
                            iconName: "delete"
                            bgColor: "transparent"
                            hoverColor: Theming.errorContainer
                            iconColor: root.dimColor
                            hoverIconColor: Theming.errorContainerOn
                            onClicked: {
                                if (root.editingId !== "")
                                    MatusNotesService.removeNote(root.editingId)
                                root.mode = "list"
                            }
                        }

                        MatusIconButton {
                            buttonSize: 32
                            iconSize: Theming.iconSizeSm
                            iconName: "check"
                            morphShape: MaterialShape.Shape.Cookie9Sided
                            bgColor: Theming.primary
                            iconColor: Theming.primaryOn
                            rippleColor: Theming.primaryOn
                            onClicked: root.saveAndBack()
                        }
                    }

                    // Title Input Field
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 10
                        color: root.fieldFill
                        // Focus ring is a functional affordance; idle hairline is glass-only
                        border.color: titleInput.activeFocus ? Theming.primary : root.fieldBorderColor
                        border.width: titleInput.activeFocus ? 2 : root.cardBorderWidth

                        Behavior on border.color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        TapHandler {
                            cursorShape: Qt.IBeamCursor
                            onTapped: titleInput.forceActiveFocus()
                        }

                        TextInput {
                            id: titleInput

                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            text: root.editingTitle
                            color: root.onSurface
                            selectionColor: Theming.withAlpha(Theming.primary, 0.4)
                            selectedTextColor: Theming.primaryOn
                            font.family: Theming.fontFamily
                            font.pixelSize: Theming.fontSizeSmall
                            font.variableAxes: Theming.fontAxesMedium
                            clip: true

                            onTextEdited: root.editingTitle = text
                            onAccepted: bodyTextEdit.forceActiveFocus()
                            Keys.onEscapePressed: root.saveAndBack()

                            MatusText {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: !titleInput.text && !titleInput.activeFocus
                                text: "Title..."
                                size: Theming.fontSizeSmall
                                weight: MatusText.Weight.Medium
                                color: root.hintColor
                            }
                        }
                    }

                    // Body Input Area
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 12
                        color: root.fieldFill
                        border.color: bodyTextEdit.activeFocus ? Theming.primary : root.fieldBorderColor
                        border.width: bodyTextEdit.activeFocus ? 2 : root.cardBorderWidth

                        Behavior on border.color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        TapHandler {
                            cursorShape: Qt.IBeamCursor
                            onTapped: bodyTextEdit.forceActiveFocus()
                        }

                        Flickable {
                            id: bodyScroll

                            function ensureCursorVisible() {
                                const cursor = bodyTextEdit.cursorRectangle
                                if (contentY >= cursor.y)
                                    contentY = cursor.y
                                else if (contentY + height <= cursor.y + cursor.height)
                                    contentY = cursor.y + cursor.height - height
                            }

                            anchors.fill: parent
                            anchors.margins: 8
                            contentWidth: width
                            contentHeight: Math.max(height, bodyTextEdit.implicitHeight)
                            clip: true

                            TextEdit {
                                id: bodyTextEdit

                                width: bodyScroll.width
                                height: Math.max(bodyScroll.height, implicitHeight)
                                text: root.editingBody
                                color: root.onSurface
                                selectionColor: Theming.withAlpha(Theming.primary, 0.4)
                                selectedTextColor: Theming.primaryOn
                                font.family: Theming.fontFamily
                                font.pixelSize: Theming.fontSizeSmall
                                font.variableAxes: Theming.fontAxesRegular
                                wrapMode: TextEdit.Wrap
                                textFormat: TextEdit.PlainText
                                onCursorRectangleChanged: bodyScroll.ensureCursorVisible()
                                onTextChanged: root.editingBody = text
                                Keys.onEscapePressed: root.saveAndBack()
                                cursorDelegate: Rectangle {
                                    visible: bodyTextEdit.cursorVisible
                                    color: Theming.primary
                                    radius: Theming.radiusTrack
                                    width: 2
                                }

                                MatusText {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    visible: bodyTextEdit.text === "" && !bodyTextEdit.activeFocus
                                    text: "Start typing note..."
                                    color: root.hintColor
                                    size: Theming.fontSizeSmall
                                }
                            }

                            ScrollBar.vertical: MatusScrollBar {
                                flickable: bodyScroll
                            }

                            MatusTrackpadWheel {
                                flickable: bodyScroll
                            }
                        }
                    }

                    // Footer Palette Toolbar
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 2
                        spacing: 4

                        Row {
                            spacing: 4

                            Repeater {
                                model: MatusNotesService.notePalette

                                delegate: Item {
                                    id: swatchItem

                                    required property string modelData
                                    required property int index

                                    readonly property bool isSelected: root.editingColor === swatchItem.modelData

                                    width: 20
                                    height: 20

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: swatchItem.modelData === "" ? root.emptySwatchFill : swatchItem.modelData
                                        border.width: swatchItem.isSelected ? 2 : 0
                                        border.color: Theming.primary

                                        MatusIcon {
                                            anchors.centerIn: parent
                                            text: swatchItem.isSelected ? "check" : (swatchItem.modelData === "" ? "block" : "")
                                            color: swatchItem.modelData === "" ? Theming.surfaceOn : Qt.rgba(0, 0, 0, 0.65)
                                            font.pixelSize: 10
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.editingColor = swatchItem.modelData
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        MatusIcon {
                            text: "schedule"
                            color: root.hintColor
                            font.pixelSize: 12
                        }

                        MatusText {
                            text: Qt.formatDateTime(new Date(), "hh:mm")
                            color: root.hintColor
                            size: Theming.fontSizeSmallest
                        }
                    }
                }
            }
        }
    }

    // Shape icon badge in notes header
    component NoteHeaderBadge: Item {
        implicitWidth: 32
        implicitHeight: 32

        MaterialShape {
            anchors.fill: parent
            shapeString: "Cookie9Sided"
            color: root.badgeFill
        }

        MatusIcon {
            anchors.centerIn: parent
            text: "sticky_note_2"
            font.pixelSize: 16
            color: root.badgeInk
        }
    }

    // Count pill badge
    component NoteCountBadge: Rectangle {
        property int count: 0

        visible: count > 0
        implicitHeight: 18
        implicitWidth: countText.implicitWidth + 10
        radius: height / 2
        color: root.isBlur ? Theming.withAlpha("#ffffff", 0.16) : (root.isMaterial ? Theming.withAlpha(Theming.primaryContainerOn, 0.15) : Theming.withAlpha(Theming.surfaceContainerHighest, 0.85))
        border.width: root.cardBorderWidth
        border.color: root.cardBorderColor

        MatusText {
            id: countText

            anchors.centerIn: parent
            text: String(parent.count)
            size: Theming.fontSizeSmallest
            weight: MatusText.Weight.Medium
            color: root.onSurface
        }
    }

    // Rich Note Card Delegate for List Views
    component NoteCardDelegate: Rectangle {
        id: cardDelegate

        property var noteData: null
        readonly property bool isTinted: noteData && noteData.color !== undefined && noteData.color !== ""
        readonly property color cardTint: isTinted ? Qt.color(noteData.color) : Theming.primary
        readonly property color cardBg: {
            if (isTinted)
                return Theming.withAlpha(cardTint, root.tintedCardAlpha)
            if (root.isBlur)
                return Theming.withAlpha("#ffffff", noteData && noteData.pinned ? 0.18 : 0.10)
            if (root.isMaterial)
                return Theming.withAlpha(root.onSurface, noteData && noteData.pinned ? 0.14 : 0.08)
            return Theming.withAlpha(noteData && noteData.pinned ? Theming.surfaceContainerHighest : Theming.surfaceContainerHigh, 0.75)
        }

        signal cardClicked
        signal pinClicked
        signal deleteClicked

        implicitHeight: contentCol.implicitHeight + 14
        radius: 14
        color: cardBg
        border.width: root.cardBorderWidth
        border.color: root.cardBorderColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        // Hover overlay tint
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theming.withAlpha(root.onSurface, hoverHandler.hovered ? Theming.opacityHover : 0)

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        HoverHandler {
            id: hoverHandler
        }

        MatusRipple {
            id: cardRipple

            anchors.fill: parent
            cornerRadius: parent.radius
        }

        // Base card click handler (behind pin/delete buttons)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => cardRipple.triggerRipple(mouse.x, mouse.y)
            onClicked: cardDelegate.cardClicked()
        }

        ColumnLayout {
            id: contentCol

            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 3

            // Title & Pin Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                MatusText {
                    Layout.fillWidth: true
                    text: root.displayText(cardDelegate.noteData)
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Pin toggle button with interactive MouseArea (z: 2)
                Item {
                    z: 2
                    implicitWidth: 24
                    implicitHeight: 24

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "push_pin"
                        fill: cardDelegate.noteData && cardDelegate.noteData.pinned ? 1 : 0
                        color: cardDelegate.noteData && cardDelegate.noteData.pinned ? (cardDelegate.isTinted ? cardDelegate.cardTint : (root.isMaterial ? root.onSurface : Theming.primary)) : Theming.withAlpha(root.onSurface, 0.4)
                        font.pixelSize: 15

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            mouse.accepted = true
                            cardDelegate.pinClicked()
                        }
                    }
                }
            }

            // Body snippet
            MatusText {
                visible: cardDelegate.noteData && cardDelegate.noteData.body !== "" && cardDelegate.noteData.body !== cardDelegate.noteData.title
                Layout.fillWidth: true
                text: cardDelegate.noteData ? root.cleanSnippet(cardDelegate.noteData.body) : ""
                size: Theming.fontSizeSmallie
                color: root.dimColor
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                lineHeight: 1.15
            }

            // Date & Delete action row
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    implicitHeight: 18
                    implicitWidth: dateRow.implicitWidth + 10
                    radius: height / 2
                    color: root.idleChipFill

                    RowLayout {
                        id: dateRow

                        anchors.centerIn: parent
                        spacing: 3

                        MatusIcon {
                            text: "schedule"
                            font.pixelSize: 10
                            color: root.dimColor
                        }

                        MatusText {
                            text: Qt.formatDateTime(new Date((cardDelegate.noteData && cardDelegate.noteData.updatedAt) || Date.now()), "d MMM, hh:mm")
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Regular
                            color: root.dimColor
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                // Quick copy icon with interactive MouseArea (z: 2)
                Item {
                    property bool copied: false

                    z: 2
                    implicitWidth: 22
                    implicitHeight: 22

                    Timer {
                        id: copyFeedbackTimer

                        interval: 1500
                        onTriggered: parent.copied = false
                    }

                    MatusIcon {
                        anchors.centerIn: parent
                        text: parent.copied ? "check" : "content_copy"
                        font.pixelSize: 14
                        color: parent.copied ? Theming.primary : Theming.withAlpha(root.onSurface, 0.6)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            mouse.accepted = true
                            if (cardDelegate.noteData) {
                                const t = cardDelegate.noteData.title && cardDelegate.noteData.title !== "Untitled" ? cardDelegate.noteData.title.trim() : ""
                                const b = (cardDelegate.noteData.body || "").trim()
                                const full = t.length > 0 ? (b.length > 0 ? t + "\n\n" + b : t) : b
                                if (full.length > 0) {
                                    Quickshell.clipboardText = full
                                    parent.copied = true
                                    copyFeedbackTimer.restart()
                                }
                            }
                        }
                    }
                }

                // Quick delete icon with interactive MouseArea (z: 2)
                Item {
                    z: 2
                    implicitWidth: 22
                    implicitHeight: 22

                    MatusIcon {
                        anchors.centerIn: parent
                        text: "delete"
                        font.pixelSize: 14
                        color: Theming.withAlpha(Theming.error, 0.75)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            mouse.accepted = true
                            cardDelegate.deleteClicked()
                        }
                    }
                }
            }
        }
    }
}

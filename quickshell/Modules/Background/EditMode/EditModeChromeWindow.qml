pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Modules.Hub
import qs.Modules.Background.EditMode as EditMode

// Fullscreen edit-mode chrome on Overlay; click-through outside masked controls
PanelWindow {
    id: chromeWindow

    property HubState hubState: null
    readonly property var currentTone: hubState ? HubRegistry.cardTone(hubState.currentChapterSlug) : null
    property int _baseContentChildren: 0
    property bool compactRows: true
    readonly property bool _flyoutOpen: chromeWindow.contentItem !== null && chromeWindow._baseContentChildren > 0 && chromeWindow.contentItem.children.length > chromeWindow._baseContentChildren

    // v1 edits the primary screen only
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    color: "transparent"
    visible: MatusEditMode.presented
    WlrLayershell.namespace: "matushell:editmode"
    WlrLayershell.layer: MatusEditMode.suppressedForPicker ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ((MatusEditMode.active && !MatusEditMode.suppressedForPicker) || MatusEditMode._focusHeld) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Drop the region mask while a MatusSplitButton / MatusSearchDropdown flyout
    // reparented onto contentItem is open so its dismiss backdrop and menu receive input.
    mask: chromeWindow._flyoutOpen ? null : chromeMask

    Component.onCompleted: {
        chromeWindow._baseContentChildren = chromeWindow.contentItem ? chromeWindow.contentItem.children.length : 0
        chromeFocus.forceActiveFocus()
    }

    Connections {
        function onSuppressedForPickerChanged() {
            if (!MatusEditMode.suppressedForPicker && MatusEditMode.active)
                chromeFocus.forceActiveFocus()
        }

        function onWidgetMenuOpenChanged() {
            if (!MatusEditMode.widgetMenuOpen)
                chromeFocus.forceActiveFocus()
        }

        function onWidgetMenuConfigOpenChanged() {
            if (!MatusEditMode.widgetMenuConfigOpen)
                chromeFocus.forceActiveFocus()
        }

        target: MatusEditMode
    }

    Region {
        id: chromeMask

        Region {
            item: chromeContent.toolbarItem
        }

        Region {
            item: chromeContent.drawerItem
        }

        Region {
            item: chromeContent.menuItem
        }

        Region {
            item: chromeContent.panelItem
        }
    }

    // Base hover sink (gotchas §14)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
    }

    // FocusScope lets subpage inputs take focus while keeping Esc / Ctrl+Z alive
    FocusScope {
        id: chromeFocus

        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (!MatusEditMode.active)
                return
            if (event.key === Qt.Key_Escape) {
                event.accepted = MatusEditMode.escapePressed()
            } else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down) && !MatusEditMode.widgetMenuOpen) {
                event.accepted = MatusEditMode.nudgeSelected(event.key, Boolean(event.modifiers & Qt.ShiftModifier))
            } else if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) {
                event.accepted = true
                if (event.modifiers & Qt.ShiftModifier)
                    MatusEditMode.redo()
                else
                    MatusEditMode.undo()
            }
        }

        EditMode.ChromeContent {
            id: chromeContent

            anchors.fill: parent
        }
    }
}

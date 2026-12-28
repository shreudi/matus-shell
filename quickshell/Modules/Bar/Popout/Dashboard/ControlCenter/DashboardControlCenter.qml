pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Bar.Sidebar.ControlCenter
import qs.Modules.Bar.Sidebar.Dialogs as Dialogs

Item {
    id: root

    property bool isOpen: false
    property var bar: null
    property real maxHeight: 0
    property alias editMode: body.editMode

    property string _activeDialog: ""
    readonly property real _clampedNaturalHeight: root.maxHeight > 0 ? Math.min(body.naturalHeight, root.maxHeight) : body.naturalHeight
    readonly property real _dialogMinHeight: root._activeDialog !== "" ? Math.round(420 * Theming.paddingMultiplier) : 0
    readonly property real _targetHeight: Math.max(body.naturalHeight, root._dialogMinHeight)

    signal closeRequested
    signal dispatchAfterCloseRequested(var actionFn)

    function openDialog(dialogId: string): void {
        root._activeDialog = dialogId
    }

    function closeDialog(): void {
        root._activeDialog = ""
    }

    function resetSession(): void {
        body.editMode = false
        root._activeDialog = ""
    }

    implicitWidth: Math.round(720 * Theming.paddingMultiplier)
    implicitHeight: root.maxHeight > 0 ? Math.min(root._targetHeight, root.maxHeight) : root._targetHeight

    Keys.onEscapePressed: event => {
        if (dialogHost.isOpen) {
            root.closeDialog()
            event.accepted = true
            return
        }
        if (body.editMode) {
            body.editMode = false
            event.accepted = true
        }
    }

    ControlCenterBody {
        id: body

        anchors.fill: parent
        isOpen: root.isOpen
        bar: root.bar
        gridConfig: MatusConfig.bar.dashboard.quickToggles
        defaultPages: MatusConfig.defaultDashboardPages
        headerStyle: MatusConfig.bar.dashboard.headerStyle
        fillGridHeight: false
        fadeOnOverflow: false
        scrollableTray: true
        translucentRecordingBg: true
        clampedHeight: root._clampedNaturalHeight
        blurProgress: dialogHost.openProgress
        onHeaderStyleSelected: style => MatusConfig.bar.dashboard.headerStyle = style
        onOpenDialogRequested: dialogId => root.openDialog(dialogId)
        onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        onCloseRequested: root.closeRequested()
    }

    // Inline detail dialog host for Wi-Fi, Bluetooth, and Audio device selection
    Dialogs.SidebarDialogHost {
        id: dialogHost

        anchors.fill: parent
        activeDialog: root._activeDialog
        effectiveMode: "float"
        bar: root.bar
        cardWidth: Math.min(Math.round(width * 0.88), Math.round(540 * Theming.paddingMultiplier))
        cardHeight: Math.min(Math.round(height * 0.88), Math.round(440 * Theming.paddingMultiplier))
        onCloseRequested: root.closeDialog()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core

Item {
    id: root

    property bool isOpen: false
    property bool settingsOpen: false
    property var bar: null
    property alias editMode: body.editMode

    signal openDialogRequested(string dialogId)
    signal dispatchAfterCloseRequested(var actionFn)
    signal closeRequested

    ControlCenterBody {
        id: body

        anchors.fill: parent
        isOpen: root.isOpen
        settingsOpen: root.settingsOpen
        bar: root.bar
        headerStyle: MatusConfig.sidebar.headerStyle
        fillGridHeight: true
        fadeOnOverflow: true
        scrollableTray: false
        onHeaderStyleSelected: style => MatusConfig.sidebar.headerStyle = style
        onOpenDialogRequested: dialogId => root.openDialogRequested(dialogId)
        onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        onCloseRequested: root.closeRequested()
    }
}

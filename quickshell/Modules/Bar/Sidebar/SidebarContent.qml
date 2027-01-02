pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Modules.Bar.Sidebar.ControlCenter as ControlCenterModule
import qs.Modules.Bar.Sidebar.Dialogs as Dialogs
import qs.Modules.Bar.Sidebar.Notifications

Item {
    id: root

    property var bar: null
    property string effectiveMode: "float"
    property bool isLeft: false
    property var hubToggleFn: null
    property bool settingsOpen: false
    property bool isOpen: false
    property bool backdropActive: root.isOpen

    property string activeDialog: ""
    property int currentPage: 0
    readonly property int pageCount: 3
    readonly property real pageSpacing: Math.round(32 * Theming.spacingMultiplier)
    readonly property real pageStep: viewsFlickable.width + root.pageSpacing

    signal closeRequested
    signal dispatchAfterCloseRequested(var actionFn)

    function openDialog(dialogId) {
        root.activeDialog = dialogId
    }

    function closeDialog() {
        root.activeDialog = ""
    }

    function goToPage(index) {
        if (index < 0 || index >= root.pageCount)
            return
        root.currentPage = index
        snapAnim.to = index * root.pageStep
        snapAnim.start()
    }

    function resetPage() {
        root.currentPage = 0
        root.activeDialog = ""
        if (viewsFlickable)
            viewsFlickable.contentX = 0
    }

    anchors.fill: parent

    Keys.onEscapePressed: event => {
        if (dialogHost.isOpen) {
            root.closeDialog()
            event.accepted = true
            return
        }
        if (controlCenterView.editMode) {
            controlCenterView.editMode = false
            event.accepted = true
            return
        }
        if (root.currentPage !== 0) {
            root.goToPage(0)
            event.accepted = true
            return
        }
        root.closeRequested()
        event.accepted = true
    }

    // Main layout: horizontal views flickable + bottom page indicator dots
    ColumnLayout {
        id: mainLayout

        anchors.fill: parent
        anchors.margins: Theming.panelPadding
        spacing: Theming.spacingSm

        layer.enabled: dialogHost.openProgress > 0.001
        layer.smooth: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 32
            blur: dialogHost.openProgress
        }

        Flickable {
            id: viewsFlickable

            property int dragStartPage: 0
            property bool releaseHandled: false

            function handleRelease() {
                if (viewsFlickable.releaseHandled)
                    return
                viewsFlickable.releaseHandled = true

                const vel = viewsFlickable.horizontalVelocity
                const delta = viewsFlickable.contentX - (viewsFlickable.dragStartPage * root.pageStep)
                const threshold = viewsFlickable.width * 0.15
                let target = viewsFlickable.dragStartPage

                if (vel > 120 || delta > threshold)
                    target = viewsFlickable.dragStartPage + 1
                else if (vel < -120 || delta < -threshold)
                    target = viewsFlickable.dragStartPage - 1

                target = Math.max(0, Math.min(target, root.pageCount - 1))
                viewsFlickable.cancelFlick()
                root.goToPage(target)
            }

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: (width * root.pageCount) + (root.pageSpacing * Math.max(0, root.pageCount - 1))
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            interactive: !controlCenterView.editMode && dialogHost.openProgress <= 0.001

            onWidthChanged: {
                if (!viewsFlickable.moving && !snapAnim.running)
                    viewsFlickable.contentX = root.currentPage * root.pageStep
            }

            onDragStarted: {
                viewsFlickable.dragStartPage = root.currentPage
                viewsFlickable.releaseHandled = false
            }

            onFlickStarted: viewsFlickable.handleRelease()
            onDragEnded: viewsFlickable.handleRelease()

            NumberAnimation {
                id: snapAnim

                target: viewsFlickable
                property: "contentX"
                duration: MatusMotion.durationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveEmphasized
                onFinished: viewsFlickable.releaseHandled = false
            }

            Row {
                spacing: root.pageSpacing
                height: viewsFlickable.height

                // Page 0: Control Center View
                ControlCenterModule.ControlCenter {
                    id: controlCenterView

                    width: viewsFlickable.width
                    height: viewsFlickable.height
                    bar: root.bar
                    isOpen: root.isOpen
                    settingsOpen: root.settingsOpen

                    onOpenDialogRequested: dialogId => root.openDialog(dialogId)
                    onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
                    onCloseRequested: root.closeRequested()
                }

                // Page 1: Notifications View
                SidebarNotification {
                    id: notificationsView

                    width: viewsFlickable.width
                    height: viewsFlickable.height
                    isOpen: root.isOpen
                    backdropActive: root.backdropActive && (root.currentPage === 1 || viewsFlickable.moving)

                    onCloseRequested: root.closeRequested()
                }

                // Page 2: Placeholder 2 View
                SidebarPlaceholder {
                    id: placeholder2View

                    width: viewsFlickable.width
                    height: viewsFlickable.height
                    icon: "dashboard_customize"
                    title: "Placeholder"
                    subtitle: "Work in progress"
                }
            }
        }

        // Page indicator dots
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theming.spacingSm

            Repeater {
                model: root.pageCount

                Rectangle {
                    required property int index

                    width: root.currentPage === index ? Math.round(16 * Theming.spacingMultiplier) : Math.round(8 * Theming.spacingMultiplier)
                    height: Math.round(8 * Theming.spacingMultiplier)
                    radius: height / 2
                    color: root.currentPage === index ? Theming.primary : Theming.outlineVariant
                    opacity: root.currentPage === index ? 1.0 : 0.5

                    Behavior on width {
                        NumberAnimation {
                            duration: MatusMotion.durationDefaultEffects
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: MatusMotion.curveDefaultEffects
                        }
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: MatusMotion.durationDefaultEffects
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: MatusMotion.durationDefaultEffects
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -Math.round(4 * Theming.spacingMultiplier)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goToPage(parent.index)
                    }
                }
            }
        }
    }

    // Modal detail dialog overlay
    Dialogs.SidebarDialogHost {
        id: dialogHost

        anchors.fill: parent
        activeDialog: root.activeDialog
        effectiveMode: root.effectiveMode
        isLeft: root.isLeft
        bar: root.bar
        onCloseRequested: root.closeDialog()
    }
}

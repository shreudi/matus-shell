pragma ComponentBehavior: Bound

import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations

Item {
    id: root

    property var bar: MatusOverlays.barContent
    property var hubToggleFn: null
    property bool settingsOpen: false
    property bool isOpen: false
    // Marker for MatusOverlays
    readonly property bool isSidebar: true
    readonly property bool isOverlay: true
    readonly property bool isPopout: false
    readonly property string toggleWidgetId: "controlCenterToggle"

    readonly property int configuredWidth: 450
    readonly property int sidebarWidth: Math.min(Math.round(configuredWidth * Theming.paddingMultiplier), screenWidth - Math.round(60 * Theming.paddingMultiplier))
    readonly property int filletSize: Theming.bulgeSize

    readonly property var screen: bar && bar.screen ? bar.screen : null
    readonly property int screenWidth: screen ? screen.width : 1920
    readonly property int screenHeight: screen ? screen.height : 1080

    readonly property string effectiveMode: {
        if (bar && bar.geometry) {
            if (bar.geometry.isWaterdrop)
                return "waterdrop"
            if (bar.geometry.isHugging)
                return "hugging"
        }
        return "float"
    }
    readonly property bool isFloat: effectiveMode === "float"
    readonly property bool isWaterdrop: effectiveMode === "waterdrop"
    readonly property bool isHugging: effectiveMode === "hugging"
    readonly property bool isConnected: !isFloat

    readonly property int frameInset: bar && bar.geometry ? bar.geometry.frameInset : 0
    readonly property int barThickness: bar && bar.geometry ? bar.geometry.thickness : 0
    readonly property bool isBarTop: bar && bar.geometry ? bar.geometry.isTop : (MatusConfig.bar.position === "top")
    readonly property bool isBarBottom: bar && bar.geometry ? bar.geometry.isBottom : (MatusConfig.bar.position === "bottom")
    readonly property bool isBarRight: bar && bar.geometry ? bar.geometry.isRight : (MatusConfig.bar.position === "right")
    readonly property bool isLeft: isBarRight
    readonly property real _waterdropPanelHeight: Math.min(screenHeight - 120, Math.round(screenHeight * 0.88))

    readonly property real leftCornerRadius: (isFloat || (isWaterdrop && !isLeft)) ? Theming.radiusLg : 0
    readonly property real rightCornerRadius: (isFloat || (isWaterdrop && isLeft)) ? Theming.radiusLg : 0
    readonly property real cornerRadiusTL: leftCornerRadius
    readonly property real cornerRadiusBL: leftCornerRadius
    readonly property real cornerRadiusTR: rightCornerRadius
    readonly property real cornerRadiusBR: rightCornerRadius

    readonly property real topClearance: {
        if (isFloat)
            return (isBarTop ? ((bar && bar.geometry ? bar.geometry.endPos : 0) + Theming.barPadding) : (frameInset + Theming.barPadding))
        if (isHugging)
            return isBarTop ? (bar && bar.geometry ? bar.geometry.endPos : 0) : frameInset
        // waterdrop: centered vertically
        return Math.round((screenHeight - _waterdropPanelHeight) / 2)
    }

    readonly property real bottomClearance: {
        if (isFloat)
            return (isBarBottom ? (screenHeight - (bar && bar.geometry ? bar.geometry.startPos : screenHeight) + Theming.barPadding) : (frameInset + Theming.barPadding))
        if (isHugging)
            return isBarBottom ? (screenHeight - (bar && bar.geometry ? bar.geometry.startPos : screenHeight)) : frameInset
        return topClearance
    }

    readonly property real edgeMargin: isFloat ? (frameInset + Theming.barPadding) : 0
    readonly property real leftMargin: isLeft ? edgeMargin : 0
    readonly property real rightMargin: !isLeft ? edgeMargin : 0

    readonly property real panelHeight: {
        if (isWaterdrop)
            return _waterdropPanelHeight
        return Math.max(300, screenHeight - topClearance - bottomClearance)
    }

    readonly property real panelY: isWaterdrop ? Math.round((screenHeight - panelHeight) / 2) : topClearance

    property real revealProgress: 0
    // Keep connected geometry within bounds; the spatial curve can overshoot.
    readonly property real visualRevealProgress: isOpen ? revealProgress : Math.max(0, Math.min(1, revealProgress))
    property bool popupRegistered: false
    property var pendingActionCallback: null

    // Background geometry, consumed by SidebarBackground in ShellBackgrounds
    readonly property real bgWidth: {
        if (isFloat)
            return sidebarWidth
        if (isHugging)
            return sidebarWidth + filletSize
        // waterdrop
        return sidebarWidth * visualRevealProgress
    }
    readonly property real bgHeight: isWaterdrop ? (panelHeight + 2 * filletSize) : panelHeight
    readonly property real bgY: isWaterdrop ? (panelY - filletSize) : panelY
    readonly property real bgX: {
        if (isLeft) {
            if (isFloat)
                return -sidebarWidth + (sidebarWidth + leftMargin) * revealProgress
            return 0
        }
        if (isFloat)
            return screenWidth - (sidebarWidth + rightMargin) * revealProgress
        return screenWidth - bgWidth
    }

    // Parallax pan contract (right-edge docked panel, or left-edge docked when isLeft)
    readonly property bool fixedMiddlePan: false
    readonly property real parallaxPanX: isLeft ? ((sidebarWidth + leftMargin) / 2) : (screenWidth - (sidebarWidth + rightMargin) / 2)

    // Connected hugging grows out of the frame band so its inner edge stays glued to the band.
    readonly property real contentRevealWidth: isHugging ? (root.frameInset + (root.sidebarWidth - root.frameInset) * root.visualRevealProgress) : root.sidebarWidth
    // Full stretch matches bar/drawer notch reveal; content scales at quarter strength below.
    readonly property real deformStretch: root._activeJelly.stretch
    readonly property var dent: {
        if ((!root.isWaterdrop && !root.isHugging) || root.isOpen || root.revealProgress > BlobJelly.closeSlapGate)
            return null
        return BlobJelly.dent(root.isLeft ? 0 : root.screenWidth, root.panelY + root.panelHeight / 2, root.panelHeight / 2, MatusConfig.bar.connectedFrameThickness, sidebarJellySlap.stretch)
    }

    property int _revealDuration: MatusMotion.durationDefaultSpatial
    property var _revealCurve: MatusMotion.curveDefaultSpatial
    readonly property real _panelRevealProgress: isFloat ? revealProgress : visualRevealProgress
    readonly property real _deformExtent: isWaterdrop ? bgWidth : (isHugging ? contentRevealWidth : 0)
    readonly property var _activeJelly: root.isWaterdrop ? sidebarJellyBlob : sidebarJellyCalm
    readonly property var _deformMatrix: (isWaterdrop || isHugging) ? root._activeJelly.matrixFor(sidebarWidth, panelHeight, false, isLeft, true, 0.25) : Qt.matrix4x4()

    signal closeRequested
    signal closeFinished

    function registerPopup() {
        if (!popupRegistered) {
            popupRegistered = true
            MatusOverlays.activePopups++
        }
    }

    function unregisterPopup() {
        if (popupRegistered) {
            popupRegistered = false
            MatusOverlays.activePopups = Math.max(0, MatusOverlays.activePopups - 1)
        }
    }

    function open() {
        if (MatusEditMode.presented || MatusPolkitService.isActive || isOpen)
            return
        if (MatusOverlays.activeOverlay && MatusOverlays.activeOverlay !== root)
            MatusOverlays.activeOverlay.close()

        MatusOverlays.activeOverlay = root
        MatusOverlays.addVisibleOverlay(root)
        registerPopup()

        clickScrim.visible = true
        root._revealDuration = root.isFloat ? MatusMotion.durationMedium4 : MatusMotion.durationDefaultSpatial
        root._revealCurve = root.isFloat ? MatusMotion.curveEmphasizedDecel : MatusMotion.curveDefaultSpatial
        isOpen = true
        revealProgress = 1

        Qt.callLater(() => {
            mainContent.forceActiveFocus()
        })
    }

    function close() {
        if (!isOpen)
            return
        MatusSoundService.playPanel(false)
        root._revealDuration = root.isFloat ? MatusMotion.durationMedium3 : MatusMotion.durationLong3
        root._revealCurve = root.isFloat ? MatusMotion.curveEmphasizedAccel : MatusMotion.curveDefaultSpatial
        isOpen = false
        revealProgress = 0
    }

    function dispatchAfterClose(actionFn) {
        if (!actionFn)
            return
        if (isOpen) {
            pendingActionCallback = actionFn
            close()
        } else {
            actionFn()
        }
    }

    function toggle() {
        isOpen ? close() : open()
    }

    function openToPage(index) {
        if (MatusEditMode.presented || MatusPolkitService.isActive)
            return
        if (!isOpen)
            open()
        mainContent.goToPage(index)
    }

    // Toggle semantics targeted at one view: close when that view is already showing
    function toggleToPage(index) {
        if (isOpen && mainContent.currentPage === index)
            close()
        else
            openToPage(index)
    }

    function finishClose() {
        if (isOpen)
            return
        clickScrim.visible = false
        unregisterPopup()
        MatusOverlays.removeVisibleOverlay(root)
        if (MatusOverlays.activeOverlay === root)
            MatusOverlays.activeOverlay = null

        const callback = root.pendingActionCallback
        root.pendingActionCallback = null
        if (callback) {
            Qt.callLater(callback)
        }

        mainContent.resetPage()
        root.closeFinished()
    }

    Component.onDestruction: {
        unregisterPopup()
        MatusOverlays.removeVisibleOverlay(root)
        if (MatusOverlays.activeOverlay === root)
            MatusOverlays.activeOverlay = null
    }

    anchors.fill: parent

    onCloseRequested: root.close()

    Behavior on revealProgress {
        // Uses MatusMotion directly because float and connected modes use different tokens.
        NumberAnimation {
            duration: root._revealDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root._revealCurve
            onRunningChanged: {
                if (!running && !root.isOpen)
                    root.finishClose()
            }
        }
    }

    // Waterdrop blob spring matching bar pill / drawer notch.
    MatusNotchJelly {
        id: sidebarJellyBlob

        source: root.isWaterdrop ? root._deformExtent : 0
    }

    // Hot slap class for the waterdrop and hugging frame dents.
    MatusSlapJelly {
        id: sidebarJellySlap

        source: (root.isWaterdrop || root.isHugging) ? root._deformExtent : 0
    }

    // Hugging rides the gentle default class.
    MatusJelly {
        id: sidebarJellyCalm

        source: root.isWaterdrop ? 0 : root._deformExtent
    }

    // Click-outside catcher
    Item {
        id: clickScrim

        visible: false
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeRequested()
        }
    }

    // Interactive content container (hugging clips to the growing frame band edge)
    Item {
        id: contentHost

        enabled: root.isOpen || root.revealProgress > 0
        x: root.isHugging ? (root.isLeft ? 0 : (root.screenWidth - root.contentRevealWidth)) : (root.isLeft ? ((root.sidebarWidth + root.leftMargin) * (root._panelRevealProgress - 1)) : (root.screenWidth - (root.sidebarWidth + root.rightMargin) * root._panelRevealProgress))
        y: root.panelY
        width: root.isHugging ? root.contentRevealWidth : root.sidebarWidth
        height: root.panelHeight
        clip: !root.isFloat

        // Full hover sink to prevent velocity tracker corruption (Gotchas §14)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: function (event) {
                mainContent.forceActiveFocus()
                event.accepted = true
            }
        }

        ClippingRectangle {
            id: contentSlot

            // Keep the FBO-backed clip's parent visible; hidden parents can leave its texture stale.
            x: root.isHugging && root.isLeft ? (root.contentRevealWidth - root.sidebarWidth) : 0
            y: 0
            width: root.isOpen || root.revealProgress > 0 ? root.sidebarWidth : 0
            height: root.isOpen || root.revealProgress > 0 ? root.panelHeight : 0
            color: "transparent"
            topLeftRadius: root.cornerRadiusTL
            topRightRadius: root.cornerRadiusTR
            bottomLeftRadius: root.cornerRadiusBL
            bottomRightRadius: root.cornerRadiusBR

            // Hugging pins left-edge sheets to the growing inner edge.
            SidebarContent {
                id: mainContent

                anchors.fill: parent
                bar: root.bar
                effectiveMode: root.effectiveMode
                isLeft: root.isLeft
                hubToggleFn: root.hubToggleFn
                settingsOpen: root.settingsOpen
                isOpen: root.isOpen
                backdropActive: root.isOpen || root.revealProgress > 0
                onCloseRequested: root.closeRequested()
                onDispatchAfterCloseRequested: fn => root.dispatchAfterClose(fn)

                transform: Matrix4x4 {
                    matrix: root._deformMatrix
                }
            }
        }
    }
}

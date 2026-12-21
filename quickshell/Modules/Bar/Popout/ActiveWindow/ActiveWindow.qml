pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Visual
import qs.Modules.Bar.Popout

Item {
    id: root

    property var bar: null
    property alias isOpen: overlay.isOpen

    readonly property int popupWidth: Math.round(350 * Theming.paddingMultiplier)
    readonly property int popupMaxMargin: 80
    readonly property int verticalBuffer: Theming.panelPadding * 2 + overlay.overshootBuffer
    readonly property real maxHeight: !bar || !bar.screen ? 600 : Math.max(300, bar.screen.height - popupMaxMargin)
    readonly property real sessionMaxHeight: Math.min(maxHeight, estimateContentHeight() + verticalBuffer)

    readonly property int iconBoxSize: Math.round(48 * Theming.paddingMultiplier)
    readonly property int chipPadH: Math.round(10 * Theming.paddingMultiplier)
    readonly property int chipPadV: Math.round(3 * Theming.paddingMultiplier)

    readonly property var toplevel: ToplevelManager.activeToplevel
    readonly property bool hasWindow: root.toplevel?.activated === true
    readonly property string appId: root.hasWindow ? root.toplevel.appId || "" : ""
    readonly property string title: root.hasWindow ? root.toplevel.title || "" : ""
    readonly property var desktopEntry: root.appId ? DesktopEntries.heuristicLookup(root.appId) : null
    readonly property string appName: root.desktopEntry?.name || root.appId
    readonly property string iconSource: {
        if (root.desktopEntry?.icon)
            return Quickshell.iconPath(root.desktopEntry.icon, true)
        if (root.appId)
            return Quickshell.iconPath(root.appId, true)
        return ""
    }
    readonly property string windowAddress: {
        const addr = root.toplevel?.HyprlandToplevel?.address
        return addr ? "0x" + addr : ""
    }
    readonly property string monitorName: Hyprland.focusedMonitor?.name || ""
    readonly property int workspaceId: Hyprland.focusedWorkspace?.id ?? 1

    signal closeFinished

    function open() {
        MatusLogger.log("Win", "Opening active window panel")
        overlay.open()
    }

    function close() {
        MatusLogger.log("Win", "Closing active window panel")
        overlay.close()
    }

    function toggle() {
        toggleWithAnchor(null)
    }

    // Anchors to the clicked widget, or falls back to the "activeWindow" layout entry
    function toggleWithAnchor(widget) {
        overlay.anchorWidget = widget || null
        overlay.toggle()
    }

    function estimateContentHeight() {
        // Padding + hero icon + divider + metadata row + actions row (window focused only)
        const metadata = Math.round(20 * Theming.fontMultiplier)
        const actions = root.hasWindow ? Theming.iconCircleSize : 0
        const gaps = Theming.spacingMd * (root.hasWindow ? 3 : 2)
        return Theming.panelPadding * 2 + root.iconBoxSize + 1 + metadata + actions + gaps
    }

    function toggleMaximize() {
        if (root.toplevel)
            root.toplevel.maximized = !root.toplevel.maximized
    }

    function toggleFullscreen() {
        if (root.toplevel)
            root.toplevel.fullscreen = !root.toplevel.fullscreen
    }

    function closeWindow() {
        if (root.toplevel)
            root.toplevel.close()
    }

    function resetEntrance() {
        iconAnim.reset()
        chipAnim.reset()
        titleAnim.reset()
        metaAnim.reset()
        actionsAnim.reset()
    }

    function startEntrance() {
        iconAnim.start()
        chipAnim.start()
        titleAnim.start()
        metaAnim.start()
        actionsAnim.start()
    }

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    // Safety net in case construction happens while already open
    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    anchors.fill: parent

    BarPopout {
        id: overlay

        bar: root.bar
        toggleWidgetId: "activeWindow"
        popupWidth: root.popupWidth
        popupHeight: root.sessionMaxHeight
        contentHeight: contentInner.implicitHeight + Theming.panelPadding * 2
        onCloseRequested: root.close()
        onCloseFinished: {
            overlay.anchorWidget = null
            root.closeFinished()
        }

        ColumnLayout {
            id: contentInner

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theming.panelPadding
            spacing: Theming.spacingMd
            focus: true

            // Hero row: app icon beside the class chip + window title
            RowLayout {
                Layout.fillWidth: true
                spacing: Theming.spacingMd

                Item {
                    id: iconBox

                    Layout.preferredWidth: root.iconBoxSize
                    Layout.preferredHeight: root.iconBoxSize

                    // Symbol fallback when no desktop icon resolves
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theming.primaryContainer
                        visible: root.iconSource === ""

                        MatusIcon {
                            anchors.centerIn: parent
                            text: root.hasWindow ? "apps" : "desktop_windows"
                            color: Theming.primaryContainerOn
                            font.pixelSize: Theming.iconSizeLg
                        }
                    }

                    Image {
                        anchors.fill: parent
                        visible: root.iconSource !== ""
                        source: root.iconSource
                        sourceSize: Qt.size(root.iconBoxSize * 2, root.iconBoxSize * 2)
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                        asynchronous: true
                    }

                    PopAnim {
                        id: iconAnim

                        target: iconBox
                        delayBase: 60
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theming.spacingSm

                    // App class chip — the hero's single accent element
                    Rectangle {
                        id: appChip

                        Layout.maximumWidth: parent.width
                        implicitWidth: chipLabel.implicitWidth + root.chipPadH * 2
                        implicitHeight: chipLabel.implicitHeight + root.chipPadV * 2
                        radius: height / 2
                        color: Theming.primaryContainer
                        visible: root.hasWindow

                        MatusText {
                            id: chipLabel

                            anchors.centerIn: parent
                            width: parent.width - root.chipPadH * 2
                            text: root.appName
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Medium
                            color: Theming.primaryContainerOn
                            elide: Text.ElideRight
                        }

                        PopAnim {
                            id: chipAnim

                            target: appChip
                            delayBase: 120
                        }
                    }

                    MatusText {
                        id: titleLabel

                        Layout.fillWidth: true
                        text: root.hasWindow ? root.title : "Workspace " + root.workspaceId
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.Medium
                        color: Theming.surfaceOn
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight

                        PopAnim {
                            id: titleAnim

                            target: titleLabel
                            delayBase: 180
                        }
                    }
                }
            }

            MatusDivider {
                Layout.fillWidth: true
            }

            // Metadata footer: monitor · workspace · Hyprland address
            RowLayout {
                id: metaRow

                Layout.fillWidth: true
                spacing: Theming.spacingLg

                RowLayout {
                    spacing: Theming.spacingSm

                    MatusIcon {
                        text: "desktop_windows"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeSm
                    }

                    MatusText {
                        text: root.monitorName || "—"
                        size: Theming.fontSizeSmaller
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    spacing: Theming.spacingSm

                    MatusIcon {
                        text: "grid_view"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeSm
                    }

                    MatusText {
                        text: "Workspace " + root.workspaceId
                        size: Theming.fontSizeSmaller
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        elide: Text.ElideRight
                    }
                }

                MatusText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    visible: root.windowAddress !== ""
                    text: root.windowAddress
                    family: Theming.fontFamilyMono
                    size: Theming.fontSizeSmaller
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    elide: Text.ElideRight
                }

                PopAnim {
                    id: metaAnim

                    target: metaRow
                    delayBase: 240
                }
            }

            // Window actions (no minimize: Hyprland ignores wlr-foreign-toplevel minimize)
            RowLayout {
                id: actionsRow

                Layout.fillWidth: true
                visible: root.hasWindow
                spacing: Theming.spacingSm

                MatusButton {
                    // Fixed width so Maximize/Restore label swaps do not shift layout
                    Layout.preferredWidth: (root.popupWidth - Theming.panelPadding * 2 - Theming.spacingSm * 2) / 3
                    size: MatusButton.Size.XS
                    textAlignment: Text.AlignHCenter
                    text: root.toplevel?.maximized ? "Restore" : "Maximize"
                    onClicked: root.toggleMaximize()
                }

                MatusButton {
                    Layout.preferredWidth: (root.popupWidth - Theming.panelPadding * 2 - Theming.spacingSm * 2) / 3
                    size: MatusButton.Size.XS
                    textAlignment: Text.AlignHCenter
                    text: "Fullscreen"
                    onClicked: root.toggleFullscreen()
                }

                MatusButton {
                    Layout.preferredWidth: (root.popupWidth - Theming.panelPadding * 2 - Theming.spacingSm * 2) / 3
                    size: MatusButton.Size.XS
                    textAlignment: Text.AlignHCenter
                    text: "Close"
                    customColor: Theming.errorContainer
                    customTextColor: Theming.errorContainerOn
                    onClicked: root.closeWindow()
                }

                PopAnim {
                    id: actionsAnim

                    target: actionsRow
                    delayBase: 300
                }
            }
        }
    }
}

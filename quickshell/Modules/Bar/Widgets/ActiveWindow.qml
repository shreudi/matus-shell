import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    readonly property var toplevel: ToplevelManager.activeToplevel
    readonly property string appId: root.toplevel?.activated ? (root.toplevel.appId || "") : ""
    readonly property string title: root.toplevel?.activated ? (root.toplevel.title || "") : ""
    readonly property var desktopEntry: root.appId ? DesktopEntries.heuristicLookup(root.appId) : null
    readonly property string iconSource: {
        if (root.desktopEntry?.icon)
            return Quickshell.iconPath(root.desktopEntry.icon, true)
        if (root.appId)
            return Quickshell.iconPath(root.appId, true)
        return ""
    }

    // Matches Hub alignment when one line is wider than the other
    readonly property int textAlign: {
        const a = MatusConfig.bar.widgets.activeWindow.alignment
        return a === "center" ? Text.AlignHCenter : a === "right" ? Text.AlignRight : Text.AlignLeft
    }

    onClicked: MatusOverlays.requestOverlay("activeWindow", "toggleWithAnchor", [root])

    onIconSourceChanged: {
        if (root.orientation === BarGeometry.Orientation.Vertical) {
            iconPop.reset()
            iconPop.start()
        }
    }

    // Zero end pads on vertical bar so the slot stays square (iconBox is barPillHeight)
    padTop: root.orientation === BarGeometry.Orientation.Vertical ? 0 : root.padH
    padBottom: root.orientation === BarGeometry.Orientation.Vertical ? 0 : root.padH

    // App class + window title column (icon-only on vertical bar)
    ColumnLayout {
        id: colLayout

        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        spacing: -Math.round(4 * Theming.spacingMultiplier)

        // Vertical app icon
        Item {
            id: iconBox

            visible: root.orientation === BarGeometry.Orientation.Vertical
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theming.barPillHeight
            implicitHeight: Theming.barPillHeight

            // Symbol fallback when no desktop icon resolves
            MatusIcon {
                anchors.centerIn: parent
                visible: root.iconSource === ""
                text: "web_asset"
                color: MatusConfig.bar.widgets.activeWindow.iconStyle === 1 ? Theming.primary : root.groupOnColor
                font.pixelSize: Theming.iconSizeLg
            }

            Image {
                anchors.centerIn: parent
                visible: root.iconSource !== ""
                width: Theming.iconSizeLg
                height: Theming.iconSizeLg
                source: root.iconSource
                sourceSize: Qt.size(Theming.iconSizeLg * 2, Theming.iconSizeLg * 2)
                fillMode: Image.PreserveAspectFit
                mipmap: true
                asynchronous: true
                layer.enabled: root.orientation === BarGeometry.Orientation.Vertical && root.iconSource !== "" && MatusConfig.bar.widgets.activeWindow.iconStyle !== 0

                layer.effect: MultiEffect {
                    colorization: 0.9
                    colorizationColor: Theming.primary
                    saturation: MatusConfig.bar.widgets.activeWindow.iconStyle === 2 ? -1 : 0
                    contrast: MatusConfig.bar.widgets.activeWindow.iconStyle === 2 ? 0.25 : 0
                    brightness: MatusConfig.bar.widgets.activeWindow.iconStyle === 2 ? -0.25 : 0.15
                }
            }

            // Expressive pop on app change; scale is visual-only, layout stays barPillHeight.
            PopAnim {
                id: iconPop

                target: iconBox
            }
        }

        MatusSwapText {
            Layout.fillWidth: root.orientation !== BarGeometry.Orientation.Vertical
            Layout.maximumWidth: Math.round(180 * Theming.paddingMultiplier)
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            readonly property bool appOnly: MatusConfig.bar.widgets.activeWindow.showMode === "app"

            visible: root.orientation !== BarGeometry.Orientation.Vertical && MatusConfig.bar.widgets.activeWindow.showMode !== "title"
            horizontalAlignment: root.textAlign
            verticalAlignment: Text.AlignVCenter
            size: appOnly ? Theming.fontSizeSmall : Theming.fontSizeSmallie
            weight: appOnly ? MatusText.Weight.Medium : MatusText.Weight.Regular
            color: appOnly ? root.groupOnColor : Theming.withAlpha(root.groupOnColor, Theming.opacityHint)
            elide: Text.ElideRight
            text: root.appId || "Desktop"
        }

        MatusSwapText {
            Layout.fillWidth: root.orientation !== BarGeometry.Orientation.Vertical
            Layout.maximumWidth: Math.round(180 * Theming.paddingMultiplier)
            Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            visible: root.orientation !== BarGeometry.Orientation.Vertical && MatusConfig.bar.widgets.activeWindow.showMode !== "app"
            horizontalAlignment: root.textAlign
            verticalAlignment: Text.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            color: root.groupOnColor
            elide: Text.ElideRight
            text: root.title || "Workspace " + (Hyprland.focusedWorkspace?.id ?? 1)
        }
    }
}

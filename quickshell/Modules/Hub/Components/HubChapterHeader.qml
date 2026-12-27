pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Modules.Hub

// Chapter view navigation header (back button and right actions)
RowLayout {
    id: root

    required property HubState hubState
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    // Reach the enclosing Hub window for system window move dragging
    readonly property var hubWindow: QsWindow.window

    implicitHeight: Math.round(56 * Theming.paddingMultiplier)
    spacing: Math.round(12 * Theming.spacingMultiplier)

    // Left: Circular Back Button
    MatusIconButton {
        id: backBtn

        Layout.alignment: Qt.AlignVCenter
        iconName: "arrow_back"
        buttonSize: Math.round(56 * Theming.paddingMultiplier)
        iconSize: Math.round(24 * Theming.fontMultiplier)
        bgColor: root.effTone.well
        hoverColor: root.effTone.pill
        iconColor: root.effTone.on
        restShape: MaterialShape.Shape.Circle
        morphShape: MaterialShape.Shape.Circle
        engage: MatusIconButton.Engage.Morph
        onClicked: {
            const ch = HubRegistry.chapterBySlug(root.hubState.currentChapterSlug)
            const hasOverview = ch?.hasOverview !== false
            if (root.hubState.subPageStack.length > 1) {
                root.hubState.closeSubPage()
            } else if (hasOverview && (root.hubState.currentSubPageSlug !== "" || root.hubState.subPageStack.length > 0)) {
                root.hubState.openRoute(root.hubState.currentChapterSlug)
            } else {
                root.hubState.openHome()
            }
        }
    }

    // Center draggable titlebar drag spacer
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: Math.round(56 * Theming.paddingMultiplier)

        DragHandler {
            target: null
            grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
            onActiveChanged: {
                if (active && root.hubWindow)
                    root.hubWindow.startSystemMove()
            }
        }
    }

    // Right Action Buttons
    RowLayout {
        Layout.alignment: Qt.AlignVCenter
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Search button
        MatusIconButton {
            id: searchBtn

            Layout.alignment: Qt.AlignVCenter
            iconName: "search"
            buttonSize: Math.round(56 * Theming.paddingMultiplier)
            iconSize: Math.round(24 * Theming.fontMultiplier)
            bgColor: root.effTone.well
            hoverColor: root.effTone.pill
            iconColor: root.effTone.on
            restShape: MaterialShape.Shape.Circle
            morphShape: MaterialShape.Shape.Circle
            engage: MatusIconButton.Engage.Morph
            onClicked: root.hubState.openSearch()
        }

        // Grid view / Home button
        MatusIconButton {
            id: gridBtn

            Layout.alignment: Qt.AlignVCenter
            iconName: "home"
            buttonSize: Math.round(56 * Theming.paddingMultiplier)
            iconSize: Math.round(24 * Theming.fontMultiplier)
            bgColor: root.effTone.well
            hoverColor: root.effTone.pill
            iconColor: root.effTone.on
            restShape: MaterialShape.Shape.Circle
            morphShape: MaterialShape.Shape.Circle
            engage: MatusIconButton.Engage.Morph
            onClicked: root.hubState.openHome()
        }
    }
}

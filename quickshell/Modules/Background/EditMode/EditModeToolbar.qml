pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes

// Top-attached concaved edit-mode toolbar
Item {
    id: root

    // Animated edit-mode scalar driving the entrance
    property real progress: 0.0
    readonly property real filletSize: Math.round(30 * Theming.radiusMultiplier)
    readonly property real bodyWidth: toolbarRow.implicitWidth + _padH * 2

    readonly property real _itemHeight: Math.round(40 * Theming.paddingMultiplier)
    readonly property real _padH: Math.round(14 * Theming.paddingMultiplier)
    readonly property real _padV: Math.round(7 * Theming.paddingMultiplier)
    readonly property real _barHeight: _itemHeight + _padV * 2

    readonly property var _sectionTabs: [
        {
            id: "widgets",
            icon: "widgets",
            title: "Widgets",
            shape: MaterialShape.Shape.Cookie6Sided
        },
        {
            id: "bar",
            icon: "dock_to_bottom",
            title: "Bar",
            shape: MaterialShape.Shape.Pill
        },
        {
            id: "dock",
            icon: "bottom_drawer",
            title: "Dock & Launcher",
            shape: MaterialShape.Shape.Cookie4Sided
        }
    ]

    readonly property int _activeTabIndex: {
        for (var i = 0; i < _sectionTabs.length; i++) {
            if (_sectionTabs[i].id === MatusEditMode.drawerSection)
                return i
        }
        return 0
    }

    implicitWidth: root.bodyWidth + root.filletSize * 2
    implicitHeight: root._barHeight
    width: implicitWidth
    height: implicitHeight
    opacity: Math.min(1.0, root.progress * 1.5)

    Row {
        id: toolbarRow

        anchors.centerIn: parent
        spacing: Math.round(8 * Theming.spacingMultiplier)

        // Catalog / edit drawer toggle
        MatusIconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "edit"
            buttonSize: root._itemHeight
            iconSize: Theming.iconSizeSm
            bgColor: active ? Theming.primary : Theming.primaryContainer
            iconColor: active ? Theming.primaryOn : Theming.primaryContainerOn
            hoverColor: Theming.primary
            hoverIconColor: Theming.primaryOn
            active: MatusEditMode.drawerOpen
            clickable: true
            onClicked: MatusEditMode.drawerOpen = !MatusEditMode.drawerOpen
        }

        // Section selector
        MatusTabStrip {
            anchors.verticalCenter: parent.verticalCenter
            animateReveal: false
            uniformTabWidths: false
            tabHeight: root._itemHeight - Math.round(8 * Theming.paddingMultiplier)
            pillPadding: Math.round(4 * Theming.paddingMultiplier)
            tabPaddingH: Math.round(12 * Theming.paddingMultiplier)
            activeTab: root._activeTabIndex
            tabs: root._sectionTabs
            onTabSelected: index => {
                var tab = root._sectionTabs[index]
                if (tab)
                    MatusEditMode.openCatalogue(tab.id)
            }
        }

        // Always show alignment grid toggle
        MatusIconButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: MatusConfig.backgroundWidgets.alwaysShowGrid ? "grid_on" : "grid_off"
            buttonSize: root._itemHeight
            iconSize: Theming.iconSizeSm
            bgColor: active ? Theming.primary : Theming.primaryContainer
            iconColor: active ? Theming.primaryOn : Theming.primaryContainerOn
            hoverColor: Theming.primary
            hoverIconColor: Theming.primaryOn
            active: MatusConfig.backgroundWidgets.alwaysShowGrid
            clickable: true
            onClicked: {
                MatusConfig.backgroundWidgets.alwaysShowGrid = !MatusConfig.backgroundWidgets.alwaysShowGrid
                MatusLogger.log("Edit", "Always show grid " + (MatusConfig.backgroundWidgets.alwaysShowGrid ? "on" : "off"))
            }
        }

        // Undo / Redo group: tonal pill holding two shape-morphing icon
        // buttons (circle at rest, cookie7sided on hover)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: historyRow.width + 2 * Math.round(6 * Theming.paddingMultiplier)
            height: root._itemHeight
            radius: height / 2
            color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

            Row {
                id: historyRow

                anchors.centerIn: parent
                spacing: Math.round(6 * Theming.spacingMultiplier)

                // Undo
                MatusIconButton {
                    iconName: "undo"
                    buttonSize: root._itemHeight - Math.round(6 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    flat: false
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Cookie7Sided
                    bgColor: Theming.primaryContainer
                    hoverColor: Theming.primary
                    iconColor: Theming.primaryContainerOn
                    hoverIconColor: Theming.primaryOn
                    rippleColor: Theming.surfaceOn
                    clickable: MatusEditMode.canUndo
                    opacity: MatusEditMode.canUndo ? 1.0 : Theming.opacityDisabled
                    onClicked: MatusEditMode.undo()
                }

                // Redo
                MatusIconButton {
                    iconName: "redo"
                    buttonSize: root._itemHeight - Math.round(6 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    flat: false
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Cookie7Sided
                    bgColor: Theming.primaryContainer
                    hoverColor: Theming.primary
                    iconColor: Theming.primaryContainerOn
                    hoverIconColor: Theming.primaryOn
                    rippleColor: Theming.surfaceOn
                    clickable: MatusEditMode.canRedo
                    opacity: MatusEditMode.canRedo ? 1.0 : Theming.opacityDisabled
                    onClicked: MatusEditMode.redo()
                }
            }
        }

        // Done
        MatusButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "check"
            text: "Done"
            size: MatusButton.Size.M
            customColor: Theming.primary
            customTextColor: Theming.primaryOn
            onClicked: MatusEditMode.closeEditMode()
        }
    }
}

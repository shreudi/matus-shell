pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Modules.Hub

Item {
    id: root

    required property HubState hubState
    property int activeProvider: WallpaperPickerTypes.Provider.Local
    property int weMode: WallpaperPickerTypes.WeMode.Installed
    property bool hasOpenPopup: false
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubWindow: QsWindow.window

    signal providerSelected(int index)
    signal weModeSelected(int mode)
    signal dismissPopupsRequested

    implicitHeight: Math.round(56 * Theming.paddingMultiplier)

    // Full-header drag handler for empty areas between controls
    DragHandler {
        target: null
        grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
        onActiveChanged: {
            if (active && root._hubWindow)
                root._hubWindow.startSystemMove()
        }
    }

    // Dismiss open popups when clicking empty header space
    MouseArea {
        anchors.fill: parent
        visible: root.hasOpenPopup
        onClicked: root.dismissPopupsRequested()
    }

    // Left: Circular Back Button
    MatusIconButton {
        id: backBtn

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        iconName: "arrow_back"
        buttonSize: Math.round(56 * Theming.paddingMultiplier)
        iconSize: Theming.iconSizeXl
        bgColor: root.effTone.well
        hoverColor: root.effTone.pill
        iconColor: root.effTone.on
        restShape: MaterialShape.Shape.Circle
        morphShape: MaterialShape.Shape.Circle
        engage: MatusIconButton.Engage.Morph
        onClicked: root.hubState.closeWallpaperPicker()
    }

    // Center: Provider tab strip (strictly centered in the header)
    MatusTabStrip {
        id: providerTabs

        anchors.centerIn: parent
        animateReveal: false
        uniformTabWidths: false
        tabHeight: Math.round(42 * Theming.paddingMultiplier)
        tabPaddingH: Math.round(14 * Theming.paddingMultiplier)
        tone: root.effTone
        activeTab: root.activeProvider
        tabs: [
            {
                icon: "folder_open",
                title: "Local",
                shape: MaterialShape.Shape.Cookie6Sided
            },
            {
                icon: "animation",
                title: "Wallpaper Engine",
                shape: MaterialShape.Shape.SoftBurst
            },
            {
                icon: "explore",
                title: "Wallhaven",
                shape: MaterialShape.Shape.Clover8Leaf
            }
        ]
        onTabSelected: index => root.providerSelected(index)
    }

    // Right: Wallpaper Engine Installed/Workshop tab strip
    MatusTabStrip {
        id: weModeTabs

        readonly property bool _shown: root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine && !MatusConfig.wallpaper.parallaxEnabled

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        animateReveal: false
        uniformTabWidths: false
        tabHeight: Math.round(42 * Theming.paddingMultiplier)
        tabPaddingH: Math.round(12 * Theming.paddingMultiplier)
        tone: root.effTone
        activeTab: root.weMode
        opacity: _shown ? 1.0 : 0.0
        visible: opacity > 0.01
        enabled: _shown
        tabs: [
            {
                icon: "download_done",
                title: "Installed",
                shape: MaterialShape.Shape.Cookie4Sided
            },
            {
                icon: "storefront",
                title: "Workshop",
                shape: MaterialShape.Shape.Flower
            }
        ]
        onTabSelected: index => root.weModeSelected(index)

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }
    }
}

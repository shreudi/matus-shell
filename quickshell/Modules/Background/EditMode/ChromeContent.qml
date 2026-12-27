pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual

// Chrome visuals host; input is gated by EditModeChromeWindow's mask
Item {
    id: root

    property Item _lentBackdrop: null

    readonly property alias toolbarItem: toolbar
    readonly property alias drawerItem: drawer
    readonly property alias menuItem: widgetMenu
    readonly property alias panelItem: widgetConfigPanel
    readonly property real progress: MatusEditMode.progress
    readonly property var _cardTransform: MatusEditMode.currentTransform
    readonly property Item _windowHost: root.QsWindow?.contentItem ?? null
    readonly property var _windowScreen: root.QsWindow?.window?.screen ?? null
    readonly property string _wallpaperUrl: Theming.liquidGlassActive ? MatusWallpaperService.wallpaperUrlForScreen(root._windowScreen) : ""

    Component.onDestruction: {
        if (root._lentBackdrop)
            MatusGlassBackdrops.unregister(root._lentBackdrop)
    }

    // Shared clear mipmapped backdrop for EditMode toolbar, menu, and config panel
    Loader {
        id: sharedGlassLoader

        active: Theming.liquidGlassActive && root.visible && root._wallpaperUrl !== ""
        onItemChanged: {
            if (sharedGlassLoader.item)
                MatusGlassBackdrops.register(root._windowHost, sharedGlassLoader.item)
            else
                MatusGlassBackdrops.unregister(root._lentBackdrop)
            root._lentBackdrop = sharedGlassLoader.item
        }

        sourceComponent: MatusGlassSource {
            active: Theming.liquidGlassActive && root.visible
            preblur: false
            screen: root._windowScreen
            wallpaperUrl: root._wallpaperUrl
            blurMax: Theming.liquidBlurMax
        }
    }

    // Widget catalog sidebar on the left of the card
    EditModeDrawer {
        id: drawer

        progress: MatusEditMode.drawerProgress
    }

    EditModeToolbar {
        id: toolbar

        progress: root.progress
        // Centered directly above the poster card, following its shift
        // when the drawer opens (same transform drives the canvas)
        x: Math.min(Math.max(0, Math.round(root._cardTransform.x + (parent.width * root._cardTransform.scale - width) / 2)), Math.max(0, parent.width - width))
        // Clamp progress <= 1 so spatial overshoot never opens a gap at y = 0
        y: Math.round(-(1 - Math.min(1.0, root.progress)) * height)
    }

    // Per-widget context menu: declared after the drawer/toolbar layer so
    // it always renders above the sidebar and top bar
    EditWidgetMenu {
        id: widgetMenu
    }

    // Per-widget options panel, anchored beside the widget like the menu;
    // topmost chrome layer for the same reason
    EditWidgetConfigPanel {
        id: widgetConfigPanel
    }
}

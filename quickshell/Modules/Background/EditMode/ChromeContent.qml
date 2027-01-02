pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import qs.Core
import qs.Components.Visual
import qs.Modules.UnifiedShell

// Chrome visuals host; input is gated by EditModeChromeWindow's mask
Item {
    id: root

    readonly property alias toolbarItem: toolbar
    readonly property alias drawerItem: drawer
    readonly property alias menuItem: widgetMenu
    readonly property alias panelItem: widgetConfigPanel
    readonly property real progress: MatusEditMode.progress
    readonly property var _cardTransform: MatusEditMode.currentTransform

    // Unified SDF field for EditModeDrawer + EditModeToolbar (exact concave fillets in both Material & Liquid Glass)
    Item {
        anchors.fill: parent
        opacity: Theming.liquidGlassActive ? 1.0 : Theming.shellSurfaceOpacity
        layer.enabled: !Theming.liquidGlassActive && Theming.shellSurfaceOpacity < 0.999

        BlobField {
            id: chromeField

            anchors.fill: parent
            tint: Theming.surface
            floatTint: Theming.surface
            smoothing: 14
            framed: false
            shadowEnabled: MatusConfig.appearance.shadows.enabled
            shadowRadius: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
            borderWidth: Theming.shellBorderWidth
            borderColor: Theming.shellBorderBaseColor
            borderOpacity: Theming.shellBorderLayerOpacity
            liquidGlass: Theming.liquidGlassActive
            providesBackdrop: true
            shapes: {
                const out = []
                const tf = toolbar.filletSize
                const df = drawer.filletSize
                const showToolbar = toolbar.visible && toolbar.bodyWidth > 0 && toolbar.height > 0 && (toolbar.y + toolbar.height > 0)
                const showDrawer = drawer.visible && drawer.width > df && drawer.height > 0 && (drawer.x + drawer.width - df > 0)

                if (showToolbar || showDrawer) {
                    const edgePad = Math.max(tf, df)
                    out.push(BlobFieldShapes.edgeShape("editTopEdge", Qt.rect(-edgePad, -edgePad, root.width + 2 * edgePad, edgePad), 0))
                }
                if (showToolbar) {
                    out.push(BlobFieldShapes.bodyShape("editToolbar", Qt.rect(toolbar.x + tf, toolbar.y, toolbar.bodyWidth, toolbar.height), {
                        tl: 0,
                        tr: 0,
                        bl: tf,
                        br: tf
                    }, {
                        joins: "editTopEdge",
                        fuse: tf,
                        material: 0
                    }))
                }
                if (showDrawer) {
                    out.push(BlobFieldShapes.edgeShape("editDrawerBottom", Qt.rect(-df, root.height, root.width + 2 * df, df), 0))
                    out.push(BlobFieldShapes.bodyShape("editDrawer", Qt.rect(drawer.x, drawer.y, Math.max(0, drawer.width - df), drawer.height), {
                        tl: 0,
                        tr: 0,
                        bl: 0,
                        br: 0
                    }, {
                        joins: ["editTopEdge", "editDrawerBottom"],
                        fuse: df,
                        material: 0
                    }))
                }
                return out
            }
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

    // Control hints strip below the poster card (outside chromeMask, click-through)
    MatusText {
        id: controlHints

        readonly property real _cardCenterX: root._cardTransform.x + (root.width * root._cardTransform.scale) / 2
        readonly property real _cardBottomY: root._cardTransform.y + root.height * root._cardTransform.scale
        readonly property real _bottomMargin: Math.max(0, root.height - _cardBottomY)

        text: "Shift · Snap to grid   •   Alt · Free move   •   Arrows · Nudge   •   Right-click · Options"
        size: Theming.fontSizeSmaller
        weight: MatusText.Weight.Medium
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        horizontalAlignment: Text.AlignHCenter
        opacity: Math.max(0, Math.min(1, root.progress))
        visible: opacity > 0.001
        x: Math.min(Math.max(12 * Theming.paddingMultiplier, Math.round(_cardCenterX - width / 2)), Math.max(12 * Theming.paddingMultiplier, root.width - width - 12 * Theming.paddingMultiplier))
        y: Math.min(Math.round(_cardBottomY + Math.max(8 * Theming.paddingMultiplier, (_bottomMargin - height) / 2)), Math.max(0, root.height - height - 8 * Theming.paddingMultiplier))
    }
}

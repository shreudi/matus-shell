pragma ComponentBehavior: Bound

import "../../../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Modules.UnifiedShell
import qs.Modules.Hub.Components
import qs.Modules.Lockscreen.Components as LockUI

// Live preview of the lockscreen password field over the blurred wallpaper
HubIllustratorCard {
    id: root

    Layout.fillWidth: true
    icon: "lock"
    title: "Element preview"
    subtitle: "Live preview using shared shell surface, shadow, border, and transparency"
    contentSpacing: Math.round(12 * Theming.spacingMultiplier)

    // Miniature lockscreen stage
    Item {
        id: previewStage

        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(140 * Theming.paddingMultiplier)

        LockWallStage {
            id: wallStage

            anchors.fill: parent
        }

        // Blurred wallpaper capture for Liquid Glass refraction
        ShaderEffectSource {
            id: previewBackdropSource

            anchors.fill: wallStage
            sourceItem: wallStage
            live: Theming.liquidGlassActive
            smooth: true
            recursive: false
            visible: false
        }

        Item {
            id: previewBackdropAdapter

            readonly property bool ready: Theming.liquidGlassActive && previewBackdropSource.width > 0 && previewBackdropSource.height > 0
            readonly property Item texture: previewBackdropSource
            readonly property real grain: 1

            width: 0
            height: 0
            visible: false
        }

        // Shared SDF chrome field matching LockscreenSurface styling
        BlobField {
            anchors.fill: parent
            tint: Theming.surface
            floatTint: Theming.surface
            floatAlpha: Theming.shellSurfaceOpacity
            smoothing: 14
            framed: false
            shadowEnabled: MatusConfig.appearance.shadowsEnabled
            shadowRadius: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
            borderWidth: Theming.shellBorderWidth
            borderColor: Theming.shellBorderBaseColor
            borderOpacity: Theming.shellBorderLayerOpacity
            liquidGlass: Theming.liquidGlassActive
            providesBackdrop: true
            backdropOverride: previewBackdropAdapter
            sceneOrigin: Qt.point(0, 0)
            sceneSize: Qt.size(previewStage.width, previewStage.height)
            shapes: {
                if (passwordField.width <= 0 || passwordField.height <= 0)
                    return []
                const r = passwordField.height / 2
                return [BlobFieldShapes.bodyShape("lockPasswordPreview", Qt.rect(passwordField.x, passwordField.y, passwordField.width, passwordField.height), {
                        tl: r,
                        tr: r,
                        br: r,
                        bl: r
                    }, {
                        material: 1
                    })]
            }
        }

        // Real password field, empty state
        LockUI.LockPasswordField {
            id: passwordField

            anchors.centerIn: parent
            buffer: ""
        }
    }
}

pragma ComponentBehavior: Bound

import "../../../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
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
            live: Theming.liquidGlassActive && previewStage.visible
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
        LockUI.LockBlobField {
            anchors.fill: parent
            backdropOverride: previewBackdropAdapter
            sceneOrigin: Qt.point(0, 0)
            sceneSize: Qt.size(previewStage.width, previewStage.height)
            shapes: {
                if (passwordField.width <= 0 || passwordField.height <= 0)
                    return []
                return [BlobFieldShapes.pillShape("lockPasswordPreview", Qt.rect(passwordField.x, passwordField.y, passwordField.width, passwordField.height), {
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

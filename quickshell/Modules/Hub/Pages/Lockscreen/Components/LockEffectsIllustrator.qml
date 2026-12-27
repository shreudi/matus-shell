pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Modules.Hub.Components

// Live preview of lockscreen wallpaper blur, tint wash, and vignette
HubIllustratorCard {
    id: root

    implicitWidth: parent ? parent.width : 0
    Layout.fillWidth: true
    icon: "blur_on"
    title: "Background & Effects"
    subtitle: "Live wallpaper preview (blur, tint wash and vignette follow the sliders below)"
    contentSpacing: Math.round(12 * Theming.spacingMultiplier)

    // Preview stage
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(190 * Theming.paddingMultiplier)

        LockWallStage {
            anchors.fill: parent
        }

        // Live effect readouts
        Flow {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.round(10 * Theming.paddingMultiplier)
            spacing: Math.round(6 * Theming.spacingMultiplier)

            MatusChip {
                tone: root.effTone
                clickable: false
                nudgeOnHover: false
                showIcon: false
                textAlignment: Text.AlignHCenter
                size: MatusChip.Size.XXS
                customColor: root.effTone ? root.effTone.cont : Theming.primaryContainer
                customTextColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                text: "Blur " + (MatusConfig.configLoaded ? MatusConfig.lockscreen.blurStrength : 100) + "%"
            }

            MatusChip {
                tone: root.effTone
                clickable: false
                nudgeOnHover: false
                showIcon: false
                textAlignment: Text.AlignHCenter
                size: MatusChip.Size.XXS
                customColor: root.effTone ? root.effTone.cont : Theming.primaryContainer
                customTextColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                text: "Tint " + (MatusConfig.configLoaded ? MatusConfig.lockscreen.tintStrength : 0) + "%"
            }

            MatusChip {
                tone: root.effTone
                clickable: false
                nudgeOnHover: false
                showIcon: false
                textAlignment: Text.AlignHCenter
                size: MatusChip.Size.XXS
                customColor: root.effTone ? root.effTone.cont : Theming.primaryContainer
                customTextColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
                text: "Vignette " + (MatusConfig.configLoaded ? MatusConfig.lockscreen.vignetteStrength : 65) + "%"
            }
        }
    }
}

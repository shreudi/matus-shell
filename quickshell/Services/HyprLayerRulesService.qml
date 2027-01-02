pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services

Item {
    id: root

    property bool _pendingHyprLayerRules: false

    function updateHyprlandLayerRules(): void {
        const appearance = MatusConfig.appearance
        // OLED mode and Liquid Glass render opaque surfaces (Liquid Glass refracts directly at alpha 1).
        const isTransparent = !appearance.oledMode && appearance.surfaceStyle !== "liquid" && appearance.baseTransparency > 0 && appearance.baseTransparency < 1.0
        const effectiveBlur = appearance.blurEnabled && isTransparent
        const ignoreVal = Math.max(0, appearance.baseTransparency - 0.03).toFixed(2)
        let luaScript = "hl.layer_rule({ name = 'matushell-blur', match = { namespace = '^matushell:.*' }, blur = " + (effectiveBlur ? "true" : "false") + " }); "
        if (effectiveBlur)
            luaScript += "hl.layer_rule({ name = 'matushell-ignore-alpha', match = { namespace = '^matushell:.*' }, ignore_alpha = " + ignoreVal + " }); "
        luaScript += MatusWindowFrost.hyprlandLayerRuleLua()
        luaScript += "hl.layer_rule({ name = 'matushell-nonblur', match = { namespace = '^matushell:(reservation|wallpaper|screencorners|bgwidgets|snip|colorpicker|notifimagecache|adaptiveshadow|overview)$' }, blur = false }); "
        luaScript += "hl.layer_rule({ name = 'matushell-overview-rules', match = { namespace = '^matushell:overview$' }, blur = false, no_anim = true, ignore_alpha = 0.0 }); "
        luaScript += "hl.layer_rule({ name = 'skwd-paper-noanim', match = { namespace = '^skwd-paper.*' }, no_anim = true }); "
        luaScript += "hl.layer_rule({ name = 'skwd-wall-noanim', match = { namespace = '^skwd-wall.*' }, no_anim = true });"
        root._pendingHyprLayerRules = !MatusDaemonService.send("hypr_eval", {
            "script": luaScript
        })
    }

    Component.onCompleted: {
        if (MatusConfig.configLoaded)
            updateHyprlandLayerRules()
    }

    Connections {
        function onConfigLoadedChanged() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: MatusConfig
    }

    Connections {
        function onColorsReloaded() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: Theming
    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "configreloaded" && MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: Hyprland
    }

    Connections {
        function onIsConnectedChanged() {
            if (MatusDaemonService.isConnected && root._pendingHyprLayerRules && MatusConfig.configLoaded) {
                root._pendingHyprLayerRules = false
                root.updateHyprlandLayerRules()
            }
        }

        target: MatusDaemonService
    }

    Connections {
        function onBaseTransparencyChanged() {
            if (MatusConfig.configLoaded)
                frostRuleDebounce.schedule()
        }

        function onOledModeChanged() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        function onBlurEnabledChanged() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        function onSurfaceStyleChanged() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: MatusConfig.appearance
    }

    Connections {
        function onDimStrengthChanged() {
            if (MatusConfig.configLoaded)
                frostRuleDebounce.schedule()
        }

        function onEnabledChanged() {
            if (MatusConfig.configLoaded)
                root.updateHyprlandLayerRules()
        }

        target: MatusConfig.wallpaper.windowBlur
    }

    // One hyprctl eval per dim-strength slider drag, not per step
    MatusDebounce {
        id: frostRuleDebounce

        onTriggered: root.updateHyprlandLayerRules()
    }
}

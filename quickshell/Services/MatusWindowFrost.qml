pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Single owner of window frost gating, ramp/dim math, and compositor layerrule.
Item {
    id: root

    readonly property string frostNamespace: "matushell:frost"

    function shellFrostActive(monitor: var): bool {
        return _frostActive(monitor, false)
    }

    function compositorFrostActive(monitor: var): bool {
        return _frostActive(monitor, true)
    }

    function _frostActive(monitor: var, compositor: bool): bool {
        if (!MatusConfig.configLoaded || MatusWallpaperService.walldRendering !== compositor)
            return false
        if (MatusGamemodeService.active && MatusConfig.services.gamemode.disableWindowBlur)
            return false
        return MatusConfig.wallpaper.windowBlur.enabled && MatusHyprlandState.monitorHasWindows(monitor) && !MatusHyprlandState.isMonitorFullscreen(monitor) && !MatusLockService.locked
    }

    // Compositor scrim ramp: the top crosses the discard threshold before the
    // bottom so the frost sweeps down over the fade instead of popping.
    function frostTopAlpha(): real {
        return 0.02 + 0.58 * MatusConfig.wallpaper.windowBlur.dimStrength / 100.0
    }

    function frostBottomAlpha(): real {
        return 0.016 + 0.464 * MatusConfig.wallpaper.windowBlur.dimStrength / 100.0
    }

    function frostIgnoreAlpha(): real {
        return 0.95 * frostBottomAlpha()
    }

    function shellDimAlpha(): real {
        return 0.6 * MatusConfig.wallpaper.windowBlur.dimStrength / 100.0
    }

    // Complete frost layerrule, emitted by HyprLayerRulesService.updateHyprlandLayerRules().
    // Own blur flag tied to the feature toggle so chrome transparency edges
    // (baseTransparency 0/1, OLED) never degrade the frost to dim-only.
    function hyprlandLayerRuleLua(): string {
        return "hl.layer_rule({ name = 'matushell-frost-rules', match = { namespace = '^" + frostNamespace + "$' }, blur = " + (MatusConfig.wallpaper.windowBlur.enabled ? "true" : "false") + ", ignore_alpha = " + frostIgnoreAlpha() + ", no_anim = false, animation = 'fade' }); "
    }
}

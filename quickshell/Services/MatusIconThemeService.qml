pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

// Installed icon theme catalog, live app-icon lookup, and daemon-backed apply.
Item {
    id: root

    property var themes: []
    property string systemTheme: Quickshell.env("QS_ICON_THEME") || ""
    property bool matugenManaged: false
    property bool loading: false
    property var iconMap: ({})
    property string resolvedFor: ""
    property int revision: 0
    readonly property string configuredTheme: MatusConfig.appearance.iconTheme
    readonly property string activeTheme: root._appliedTheme || root.resolvedFor || root.configuredTheme || root.systemTheme
    readonly property var current: root.themes.find(t => t.id === root.activeTheme) ?? null

    property string _appliedTheme: ""
    property string _pendingResolveTheme: ""

    function load(): void {
        if (root.themes.length === 0 && !root.loading)
            root.refresh()
    }

    function refresh(): void {
        if (root.loading)
            return
        if (!MatusDaemonService.send("icon_theme_list")) {
            root.loading = false
            return
        }
        root.loading = true
    }

    function apply(themeId: string): void {
        MatusConfig.appearance.iconTheme = themeId
        MatusDaemonService.send("icon_theme_apply", {
            "theme": themeId,
            "isDark": Theming.isDark
        })
    }

    function reset(): void {
        MatusConfig.appearance.iconTheme = ""
        MatusDaemonService.send("icon_theme_apply", {
            "theme": "",
            "isDark": Theming.isDark
        })
    }

    function resolve(iconName, entryId): string {
        void root.revision
        const name = iconName ? String(iconName) : ""
        const id = entryId ? String(entryId) : ""

        if (name !== "" && !name.includes("/")) {
            const direct = root._lookup(name)
            if (direct !== "")
                return direct
            // AppImageLauncher icons: appimagekit_<hash>_<name>
            const appImg = name.replace(/^appimagekit_[0-9a-f]+_/i, "")
            if (appImg !== name) {
                const hit = root._lookup(appImg)
                if (hit !== "")
                    return hit
            }
        }

        // Absolute Icon= paths: match filename stem and reverse-DNS tail.
        if (name !== "" && name.includes("/")) {
            const base = name.split("/").pop().replace(/\.(png|svg|xpm|ico)$/i, "").replace(/\.desktop$/i, "")
            const hit = root._lookup(base)
            if (hit !== "")
                return hit
            const last = base.split(".").pop()
            if (last && last !== base) {
                const lastHit = root._lookup(last)
                if (lastHit !== "")
                    return lastHit
            }
        }

        // Fallback to desktop entry ID, AppImage ID, or reverse-DNS tail.
        if (id !== "") {
            const cleanId = id.replace(/\.desktop$/i, "")
            const idHit = root._lookup(cleanId)
            if (idHit !== "")
                return idHit
            const appImgId = cleanId.replace(/^appimagekit_[0-9a-f]+-/i, "").replace(/_/g, "-")
            if (appImgId !== cleanId) {
                const hit = root._lookup(appImgId) || root._lookup(appImgId.replace(/-/g, ""))
                if (hit !== "")
                    return hit
            }
            const last = cleanId.split(".").pop()
            if (last && last !== cleanId) {
                const lastHit = root._lookup(last)
                if (lastHit !== "")
                    return lastHit
            }
        }

        return name !== "" ? Quickshell.iconPath(name, true) : ""
    }

    function _lookup(name: string): string {
        if (name === "")
            return ""
        const hit = root.iconMap[name] ?? root.iconMap[name.toLowerCase()]
        return hit ? "file://" + hit : ""
    }

    function _clearIconMap(): void {
        root._pendingResolveTheme = ""
        root.iconMap = ({})
        root.resolvedFor = ""
        root.revision++
    }

    function _requestResolve(themeId: string): void {
        if (!themeId) {
            root._clearIconMap()
            return
        }
        root._pendingResolveTheme = themeId
        MatusDaemonService.send("icon_theme_resolve", {
            "theme": themeId
        })
    }

    function _reapplyForMode(): void {
        if (!MatusConfig.configLoaded || !MatusDaemonService.isConnected)
            return
        MatusDaemonService.send("icon_theme_apply", {
            "theme": root.configuredTheme,
            "isDark": Theming.isDark
        })
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("icon_theme_list", function (data) {
            root.loading = false
            if (!data)
                return
            root.systemTheme = data.systemTheme || root.systemTheme
            root.matugenManaged = data.matugenManaged ?? false
            root.themes = data.themes || []
            const target = root._appliedTheme || root.configuredTheme || root.systemTheme
            if (target !== "" && root.resolvedFor !== target)
                root._requestResolve(target)
        })
        MatusDaemonService.subscribe("icon_theme_resolve", function (data) {
            if (!data)
                return
            const resolvedTheme = data.theme || ""
            if (root._pendingResolveTheme !== "" && resolvedTheme !== root._pendingResolveTheme)
                return
            root._pendingResolveTheme = ""
            root.iconMap = data.icons || ({})
            root.resolvedFor = resolvedTheme
            root.revision++
        })
        MatusDaemonService.subscribe("icon_theme_apply", function (data) {
            if (!data)
                return
            const applied = data.appliedTheme || ""
            root.matugenManaged = data.matugenManaged ?? root.matugenManaged
            root._appliedTheme = applied
            if (applied !== "")
                root._requestResolve(applied)
            else
                root._clearIconMap()
        })
        MatusDaemonService.subscribeConnected(function () {
            root.refresh()
        })
        if (MatusDaemonService.isConnected)
            root.load()
    }

    Connections {
        function onIsDarkChanged() {
            root._reapplyForMode()
        }

        target: Theming
    }
}

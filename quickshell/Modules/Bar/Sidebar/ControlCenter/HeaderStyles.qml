pragma Singleton

import Quickshell

// Shared Control Center header style definitions and legacy alias normalization.
Singleton {
    readonly property var styles: [
        {
            id: "banner",
            label: "Banner"
        },
        {
            id: "compact",
            label: "Compact"
        },
        {
            id: "hero",
            label: "Hero"
        },
        {
            id: "headline",
            label: "Headline"
        },
        {
            id: "split",
            label: "Split"
        }
    ]

    function normalize(style) {
        const resolved = style === "media" ? "headline" : style
        for (let i = 0; i < styles.length; i++) {
            if (styles[i].id === resolved)
                return resolved
        }
        return "banner"
    }
}

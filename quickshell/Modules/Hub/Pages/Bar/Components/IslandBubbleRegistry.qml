pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

// Metadata catalog for the Dynamic Island flanking bubbles
Singleton {
    id: root

    readonly property int maxPerSide: 3

    readonly property list<var> _defaultStyleOptions: [
        {
            label: "Simple",
            value: "simple"
        },
        {
            label: "Material",
            value: "material"
        }
    ]

    readonly property list<var> allBubbles: [
        {
            id: "media",
            name: "Media",
            icon: "music_note",
            styleOptions: ["Simple", "Material"]
        },
        {
            id: "clocktools",
            name: "Clock Tools",
            icon: "timer",
            styleOptions: ["Simple", "Material"]
        },
        {
            id: "controlcenter",
            name: "Control Center",
            icon: "tune",
            styleOptions: ["Simple", "Material"]
        },
        {
            id: "notifications",
            name: "Notifications",
            icon: "notifications",
            styleOptions: ["Simple", "Material"]
        },
        {
            id: "weather",
            name: "Weather",
            icon: "partly_cloudy_day",
            styleOptions: ["Simple", "Material"]
        }
    ]

    // Mirrors BarWidgetRegistry API so BarSectionLayout accepts either registry
    function getWidget(id: string): var {
        for (let i = 0; i < root.allBubbles.length; i++) {
            if (root.allBubbles[i].id === id)
                return root.allBubbles[i]
        }
        return {
            id: id,
            name: id,
            icon: "bubble_chart",
            styleOptions: []
        }
    }

    function getAvailableWidgets(usedIds: var): var {
        const used = usedIds || []
        if (used.length >= root.maxPerSide)
            return []
        return root.allBubbles.filter(b => !used.includes(b.id))
    }

    function getStyleOptions(id: string): var {
        const w = root.getWidget(id)
        return w.styleOptions || []
    }

    function getStyleValue(id: string): string {
        const styles = MatusConfig.bar.island.bubbleStyles
        if (styles && styles[id] === "material")
            return "material"
        return "simple"
    }

    function setStyleValue(id: string, value: string): void {
        const style = value === "material" ? "material" : "simple"
        const next = Object.assign({}, MatusConfig.bar.island.bubbleStyles || {})
        next[id] = style
        MatusConfig.bar.island.bubbleStyles = next
        MatusLogger.log("Set", "Island bubble style (" + id + "): " + style)
    }

    function getStyleIndex(id: string): int {
        return root.getStyleValue(id) === "material" ? 1 : 0
    }

    function setStyleByIndex(id: string, index: int): void {
        root.setStyleValue(id, index === 1 ? "material" : "simple")
    }
}

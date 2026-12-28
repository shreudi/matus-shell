pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Metadata catalog for the Dynamic Island flanking bubbles
Singleton {
    id: root

    readonly property int maxPerSide: 3

    readonly property list<var> allBubbles: [
        {
            id: "media",
            name: "Media",
            icon: "music_note",
            styleOptions: []
        },
        {
            id: "clocktools",
            name: "Clock Tools",
            icon: "timer",
            styleOptions: []
        },
        {
            id: "controlcenter",
            name: "Control Center",
            icon: "tune",
            styleOptions: []
        },
        {
            id: "notifications",
            name: "Notifications",
            icon: "notifications",
            styleOptions: []
        },
        {
            id: "weather",
            name: "Weather",
            icon: "partly_cloudy_day",
            styleOptions: []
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
        return []
    }

    function getStyleValue(id: string): string {
        return ""
    }

    function setStyleValue(id: string, value: string): void {
    }

    function getStyleIndex(id: string): int {
        return 0
    }

    function setStyleByIndex(id: string, index: int): void {
    }
}

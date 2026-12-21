pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

// Central metadata catalog for the Dynamic Island idle glances
Singleton {
    id: root

    readonly property list<var> allGlances: [
        {
            id: "clock",
            name: "Clock",
            icon: "schedule",
            styleOptions: [
                {
                    text: "Simple",
                    value: "simple"
                },
                {
                    text: "Material",
                    value: "material"
                },
                {
                    text: "Pixel",
                    value: "pixel"
                }
            ]
        },
        {
            id: "weather",
            name: "Weather",
            icon: "cloudy",
            styleOptions: [
                {
                    text: "Material",
                    value: "material"
                },
                {
                    text: "Simple",
                    value: "simple"
                }
            ]
        },
        {
            id: "network",
            name: "Network",
            icon: "signal_cellular_alt",
            styleOptions: []
        },
        {
            id: "battery",
            name: "Battery",
            icon: "battery_charging_full",
            styleOptions: [
                {
                    text: "Material",
                    value: "material"
                },
                {
                    text: "Simple",
                    value: "simple"
                }
            ]
        },
        {
            id: "notifications",
            name: "Notifications",
            icon: "notifications",
            styleOptions: []
        },
        {
            id: "dotSpacer",
            name: "Dot Spacer",
            icon: "lens",
            repeatable: true,
            styleOptions: []
        }
    ]

    // Mirrors BarWidgetRegistry API so BarSectionLayout accepts either registry
    function getWidget(id) {
        for (let i = 0; i < root.allGlances.length; i++) {
            if (root.allGlances[i].id === id)
                return root.allGlances[i]
        }
        return {
            id: id,
            name: id,
            icon: "widgets",
            styleOptions: []
        }
    }

    function getAvailableWidgets(usedIds) {
        const used = usedIds || []
        return root.allGlances.filter(g => g.repeatable || !used.includes(g.id))
    }

    function getStyleOptions(id) {
        const g = root.getWidget(id)
        // Canonical order: "simple" always first so style pickers list consistently
        return (g.styleOptions || []).slice().sort((a, b) => (b.value === "simple") - (a.value === "simple"))
    }

    function getStyleValue(id) {
        switch (id) {
        case "clock":
            return MatusConfig.bar.island.clock.style ?? "simple"
        case "weather":
            return MatusConfig.bar.island.weather.style ?? "simple"
        case "battery":
            return MatusConfig.bar.island.battery.style ?? "material"
        default:
            return ""
        }
    }

    function setStyleValue(id, value) {
        switch (id) {
        case "clock":
            MatusConfig.bar.island.clock.style = value
            MatusLogger.log("Set", "Island clock style: " + value)
            break
        case "weather":
            MatusConfig.bar.island.weather.style = value
            MatusLogger.log("Set", "Island weather style: " + value)
            break
        case "battery":
            MatusConfig.bar.island.battery.style = value
            MatusLogger.log("Set", "Island battery style: " + value)
            break
        }
    }

    function getStyleIndex(id) {
        const options = root.getStyleOptions(id)
        if (options.length === 0)
            return 0

        const current = root.getStyleValue(id)
        const idx = options.findIndex(opt => opt.value === current)
        return idx >= 0 ? idx : 0
    }

    function setStyleByIndex(id, index) {
        const options = root.getStyleOptions(id)
        if (index < 0 || index >= options.length)
            return
        root.setStyleValue(id, options[index].value)
    }
}

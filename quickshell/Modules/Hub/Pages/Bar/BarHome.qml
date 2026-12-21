pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.Bar.Components

HubPageBase {
    id: root

    property string expandedSection: ""

    readonly property bool isVerticalBar: MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right"
    readonly property bool isDynamicIslandActive: MatusOverlays.barContent ? MatusOverlays.barContent.geometry.isDynamicIslandActive : false
    readonly property var allUsedIds: [].concat(MatusConfig.bar.leftLayout, MatusConfig.bar.middleLayout, MatusConfig.bar.rightLayout)

    function availableFor() {
        return BarWidgetRegistry.getAvailableWidgets(root.allUsedIds)
    }

    function resetDropdowns() {
        root.expandedSection = ""
    }

    title: "Status Bar"

    HubSectionHeader {
        first: true
        text: "Look & Layout"
    }

    HubNavRow {
        id: barLookNavRow

        iconName: "design_services"
        title: "Bar look & style"
        subtitle: "Bar shape, position, margins, and behavior"
        onClicked: root.hubState.openSubPage("bar/look")
    }

    HubNavRow {
        id: widgetGroupingNavRow

        iconName: "dashboard_customize"
        title: "Widget grouping & styling"
        subtitle: "Widget popout mode, section grouping, group colors, pill sizing, and spacing"
        onClicked: root.hubState.openSubPage("bar/grouping")
    }

    HubNavRow {
        id: dynamicIslandNavRow

        iconName: "crop_16_9"
        title: "Dynamic island"
        subtitle: "Island style, sizing, auto-hide, and glance addons"
        onClicked: root.hubState.openSubPage("bar/island")
    }

    HubSectionHeader {
        text: "Section Layout"
    }

    BarSectionLayout {
        sectionTitle: root.isVerticalBar ? "Top Section" : "Left Section"
        layout: MatusConfig.bar.leftLayout
        availableWidgets: root.availableFor()
        expandedSection: root.expandedSection
        hubState: root.hubState
        onToggleRequest: root.expandedSection = root.expandedSection === (root.isVerticalBar ? "Top Section" : "Left Section") ? "" : (root.isVerticalBar ? "Top Section" : "Left Section")
        onUpdate: function (list) {
            MatusConfig.bar.leftLayout = list
        }
    }

    BarSectionLayout {
        sectionTitle: root.isDynamicIslandActive && !root.isVerticalBar ? "Middle Section (Replaced by Island)" : "Middle Section"
        layout: MatusConfig.bar.middleLayout
        availableWidgets: root.availableFor()
        expandedSection: root.expandedSection
        hubState: root.hubState
        allowCenterPin: true
        centeredWidget: MatusConfig.bar.middleCenteredWidget
        onCenterPinChanged: function (id) {
            MatusConfig.bar.middleCenteredWidget = id
        }
        onToggleRequest: root.expandedSection = root.expandedSection === (root.isDynamicIslandActive && !root.isVerticalBar ? "Middle Section (Replaced by Island)" : "Middle Section") ? "" : (root.isDynamicIslandActive && !root.isVerticalBar ? "Middle Section (Replaced by Island)" : "Middle Section")
        onUpdate: function (list) {
            MatusConfig.bar.middleLayout = list
        }
    }

    BarSectionLayout {
        sectionTitle: root.isVerticalBar ? "Bottom Section" : "Right Section"
        layout: MatusConfig.bar.rightLayout
        availableWidgets: root.availableFor()
        expandedSection: root.expandedSection
        hubState: root.hubState
        onToggleRequest: root.expandedSection = root.expandedSection === (root.isVerticalBar ? "Bottom Section" : "Right Section") ? "" : (root.isVerticalBar ? "Bottom Section" : "Right Section")
        onUpdate: function (list) {
            MatusConfig.bar.rightLayout = list
        }
    }
}

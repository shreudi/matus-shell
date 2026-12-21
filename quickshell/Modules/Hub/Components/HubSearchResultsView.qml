pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Pages.AboutUpdates
import qs.Modules.Hub.Pages.BackgroundWidgets
import qs.Modules.Hub.Pages.Bar
import qs.Modules.Hub.Pages.Dock
import qs.Modules.Hub.Pages.Lockscreen
import qs.Modules.Hub.Pages.Services
import qs.Modules.Hub.Pages.Style

// Instant grouped search results surface with inline controls
Item {
    id: root

    required property HubState hubState

    readonly property string _trimmedQuery: root.hubState.searchQuery.trim().toLowerCase()
    // Chapter-colocated search metadata (see Pages/*/SearchMeta.qml singletons)
    readonly property var _allEntries: [...StyleSearchMeta.entries, ...WidgetsSearchMeta.entries, ...BarSearchMeta.entries, ...DockSearchMeta.entries, ...LockSearchMeta.entries, ...ServicesSearchMeta.entries, ...AboutSearchMeta.entries]
    readonly property var allResults: root.search(root.hubState.searchQuery)
    readonly property var _resultsByChapter: {
        const groups = {}
        for (let i = 0; i < HubRegistry.chapters.length; i++)
            groups[HubRegistry.chapters[i].slug] = []
        for (let i = 0; i < root.allResults.length; i++) {
            const item = root.allResults[i]
            const resolved = item?.route ? HubRegistry.resolveRoute(item.route) : null
            if (resolved && resolved.chapterSlug && groups[resolved.chapterSlug])
                groups[resolved.chapterSlug].push(item)
        }
        return groups
    }
    readonly property bool _hasVisibleChapter: {
        if (root._trimmedQuery === "")
            return false
        if (root.allResults.length > 0)
            return true
        for (let i = 0; i < HubRegistry.chapters.length; i++) {
            const ch = HubRegistry.chapters[i]
            if (ch && ch.name && ch.name.toLowerCase().indexOf(root._trimmedQuery) !== -1)
                return true
        }
        return false
    }

    // Nav entries derive their icon from the chapter registry they deep-link to
    function navIcon(entry: var): string {
        const resolved = entry?.route ? HubRegistry.resolveRoute(entry.route) : null
        if (!resolved || !resolved.chapter)
            return entry?.iconName ?? ""
        return resolved.subPage?.iconName ?? resolved.chapter.iconName ?? entry?.iconName ?? ""
    }

    function itemMatches(item: var, terms: var): bool {
        const haystack = ((item.title || "") + " " + (item.subtitle || "") + " " + (item.keywords || "") + " " + (item.section || "") + " " + (item.configKey || "")).toLowerCase()
        for (let t = 0; t < terms.length; t++) {
            if (haystack.indexOf(terms[t]) === -1)
                return false
        }
        return true
    }

    function search(query: string): var {
        if (!query || query.trim() === "")
            return []

        const q = query.toLowerCase().trim()
        const terms = q.split(/\s+/).filter(t => t.length > 0)
        const results = []
        // Read unconditionally so a frost-path flip re-runs this binding
        const shellFrostAvailable = !MatusWallpaperService.walldRendering

        for (let i = 0; i < root._allEntries.length; i++) {
            const item = root._allEntries[i]
            if (item.requiresShellFrost && !shellFrostAvailable)
                continue
            if (root.itemMatches(item, terms)) {
                results.push(item)
                if (results.length >= 80)
                    break
            }
        }
        return results
    }

    MatusFadeFlickable {
        id: resultsFlickable

        anchors.fill: parent
        contentWidth: width
        contentHeight: resultsCol.implicitHeight + Math.round(24 * Theming.paddingMultiplier)
        boundsBehavior: Flickable.StopAtBounds
        onVisibleChanged: if (visible)
            contentY = 0

        // Base hover sink keeps delivery agent's hoveredLeafItemFound true (see gotchas §14)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        ScrollBar.vertical: MatusScrollBar {
            thickness: Theming.spacingMd
            flickable: resultsFlickable
        }

        Column {
            id: resultsCol

            width: parent.width
            spacing: Math.round(16 * Theming.spacingMultiplier)

            // Chapter Group Cards
            Repeater {
                model: HubRegistry.chapters

                delegate: Rectangle {
                    id: chapterCard

                    required property var modelData

                    readonly property var ch: modelData ?? ({})
                    readonly property string chapterSlug: ch.slug ?? ""
                    readonly property var cardTone: HubRegistry.toneFor(chapterSlug)
                    readonly property var chapterMatches: root._resultsByChapter[chapterSlug] ?? []
                    readonly property int matchCount: chapterMatches.length

                    visible: matchCount > 0 || (root._trimmedQuery !== "" && ch.name && ch.name.toLowerCase().indexOf(root._trimmedQuery) !== -1)
                    width: resultsCol.width
                    implicitHeight: cardContent.implicitHeight + Math.round(36 * Theming.paddingMultiplier)
                    radius: Math.round(32 * Theming.radiusMultiplier)
                    color: cardTone.bg

                    Column {
                        id: cardContent

                        anchors.fill: parent
                        anchors.margins: Math.round(18 * Theming.paddingMultiplier)
                        spacing: Math.round(12 * Theming.spacingMultiplier)

                        // Chapter Card Header
                        Rectangle {
                            width: parent.width
                            height: Math.round(44 * Theming.paddingMultiplier)
                            radius: Math.round(16 * Theming.radiusMultiplier)
                            color: "transparent"

                            RowLayout {
                                anchors.fill: parent
                                spacing: Math.round(12 * Theming.spacingMultiplier)

                                MaterialShapeIcon {
                                    shape: chapterCard.ch.shape ?? MaterialShape.Shape.Flower
                                    restShape: chapterCard.ch.shape ?? MaterialShape.Shape.Flower
                                    iconName: chapterCard.ch.iconName ?? "settings"
                                    iconSize: Math.round(20 * Theming.fontMultiplier)
                                    padding: Math.round(12 * Theming.paddingMultiplier)
                                    containerColor: chapterCard.cardTone.acc
                                    iconColor: chapterCard.cardTone.accOn
                                }

                                MatusText {
                                    text: chapterCard.ch.name ?? ""
                                    color: chapterCard.cardTone.on
                                    size: Math.round(20 * Theming.fontMultiplier)
                                    weight: MatusText.Weight.DemiBold
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                MatusText {
                                    text: chapterCard.matchCount === 1 ? "1 result" : chapterCard.matchCount + " results"
                                    color: chapterCard.cardTone.on
                                    opacity: 0.75
                                    size: Math.round(13 * Theming.fontMultiplier)
                                }

                                MatusIcon {
                                    text: "arrow_forward"
                                    font.pixelSize: Math.round(20 * Theming.fontMultiplier)
                                    color: chapterCard.cardTone.on
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    MatusSoundService.playUi("ui-nav")
                                    root.hubState.openRoute(chapterCard.chapterSlug)
                                }
                            }
                        }

                        // Rows Column matching HubPageBase contentCol
                        Column {
                            id: rowsCol

                            width: parent.width
                            spacing: Math.round(2 * Theming.spacingMultiplier)

                            Repeater {
                                id: rowsRepeater

                                model: chapterCard.chapterMatches

                                delegate: Column {
                                    id: rowWrapper

                                    required property var modelData
                                    required property int index

                                    readonly property bool isGroupFirst: index === 0 || modelData.section !== (rowsRepeater.model[index - 1]?.section ?? "")
                                    readonly property bool isGroupLast: index === rowsRepeater.count - 1 || modelData.section !== (rowsRepeater.model[index + 1]?.section ?? "")

                                    width: rowsCol.width
                                    spacing: Math.round(2 * Theming.spacingMultiplier)

                                    // Section Header (shown on group start)
                                    HubSectionHeader {
                                        visible: rowWrapper.modelData.section !== "" && rowWrapper.isGroupFirst
                                        first: rowWrapper.index === 0
                                        text: rowWrapper.modelData.section ?? ""
                                        tone: chapterCard.cardTone
                                    }

                                    Loader {
                                        id: rowLoader

                                        width: parent.width
                                        sourceComponent: {
                                            const type = rowWrapper.modelData.controlType
                                            if (type === "toggle")
                                                return toggleComp
                                            if (type === "stepper")
                                                return stepperComp
                                            if (type === "slider")
                                                return sliderComp
                                            if (type === "option")
                                                return optionComp
                                            if (type === "nav")
                                                return navComp
                                            return null
                                        }

                                        Binding {
                                            target: rowLoader.item
                                            property: "entry"
                                            value: rowWrapper.modelData
                                        }

                                        Binding {
                                            target: rowLoader.item
                                            property: "groupFirst"
                                            value: rowWrapper.isGroupFirst
                                        }

                                        Binding {
                                            target: rowLoader.item
                                            property: "groupLast"
                                            value: rowWrapper.isGroupLast
                                        }

                                        Binding {
                                            target: rowLoader.item
                                            property: "cardTone"
                                            value: chapterCard.cardTone
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty State
            Item {
                visible: !root._hasVisibleChapter
                width: resultsCol.width
                implicitHeight: Math.round(200 * Theming.paddingMultiplier)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(12 * Theming.spacingMultiplier)

                    MatusIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: root._trimmedQuery === "" ? "search" : "search_off"
                        font.pixelSize: Math.round(48 * Theming.fontMultiplier)
                        color: Theming.surfaceVariantOn
                        opacity: 0.6
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root._trimmedQuery === "" ? "Type to search settings" : "Nothing matches \"" + root.hubState.searchQuery + "\""
                        color: Theming.surfaceVariantOn
                        size: Math.round(16 * Theming.fontMultiplier)
                        weight: MatusText.Weight.Medium
                    }
                }
            }
        }
    }

    Component {
        id: toggleComp

        MatusToggleRow {
            property var entry: ({})
            property bool groupFirst: false
            property bool groupLast: false
            property var cardTone: HubRegistry.cardTone("style")

            width: parent ? parent.width : 0
            first: groupFirst
            last: groupLast
            tone: cardTone
            title: entry?.title ?? ""
            subtitle: entry?.subtitle ?? ""
            iconName: entry?.iconName ?? root.navIcon(entry)
            checked: MatusConfig.pathValue(entry?.configKey) ?? false
            onToggled: MatusConfig.commitPathValue(entry?.configKey, !checked)
        }
    }

    Component {
        id: stepperComp

        MatusStepperRow {
            property var entry: ({})
            property bool groupFirst: false
            property bool groupLast: false
            property var cardTone: HubRegistry.cardTone("style")

            width: parent ? parent.width : 0
            first: groupFirst
            last: groupLast
            tone: cardTone
            title: entry?.title ?? ""
            subtitle: entry?.subtitle ?? ""
            iconName: entry?.iconName ?? root.navIcon(entry)
            value: MatusConfig.pathValue(entry?.configKey) ?? entry?.from ?? 0
            from: entry?.from ?? 0
            to: entry?.to ?? 100
            stepSize: entry?.step ?? 1
            suffix: entry?.suffix ?? ""
            defaultValue: entry?.defaultValue
            onValueModified: v => MatusConfig.commitPathValue(entry?.configKey, v)
        }
    }

    Component {
        id: sliderComp

        MatusSliderRow {
            id: sliderRow

            property var entry: ({})
            property bool groupFirst: false
            property bool groupLast: false
            property var cardTone: HubRegistry.cardTone("style")

            readonly property bool isRatio: (entry?.scale === 100) || (entry?.unit === "%" && (entry?.to === undefined || entry?.to <= 1.0)) || (entry?.step !== undefined && entry?.step < 1.0)
            readonly property real valueScale: isRatio ? (entry?.scale ?? 100) : 1
            readonly property real valueOffset: entry?.offset ?? 0
            readonly property var rawVal: MatusConfig.pathValue(entry?.configKey)
            readonly property var rawDef: entry?.defaultValue

            width: parent ? parent.width : 0
            first: groupFirst
            last: groupLast
            connected: true
            tone: cardTone
            title: entry?.title ?? ""
            subtitle: entry?.subtitle ?? ""
            iconName: entry?.iconName ?? root.navIcon(entry)
            mode: entry?.mode !== undefined ? entry.mode : MatusSliderRow.Mode.Title
            revealActive: true
            updateOnRelease: entry?.updateOnRelease ?? false

            minValue: Math.round(((entry?.from ?? 0) - valueOffset) * valueScale)
            maxValue: Math.round(((entry?.to ?? (isRatio ? 1 : 100)) - valueOffset) * valueScale)
            stepSize: (entry?.step !== undefined) ? (isRatio ? Math.max(1, Math.round(entry.step * valueScale)) : entry.step) : 1
            value: Math.round(((rawVal ?? entry?.from ?? 0) - valueOffset) * valueScale)
            unit: entry?.unit !== undefined ? entry.unit : (isRatio ? "%" : "")
            defaultValue: rawDef !== undefined ? Math.round((rawDef - valueOffset) * valueScale) : undefined

            onSliderValueChanged: function (newValue) {
                const valToSet = isRatio ? (Math.round(valueOffset * valueScale + newValue) / valueScale) : newValue
                MatusConfig.commitPathValue(entry?.configKey, valToSet)
            }
            onResetClicked: {
                if (entry?.defaultValue !== undefined) {
                    MatusConfig.commitPathValue(entry.configKey, entry.defaultValue, true)
                }
            }
        }
    }

    Component {
        id: optionComp

        // Cycles through the page's picker values on click, writing the config directly
        MatusConnectedRow {
            id: optionRow

            property var entry: ({})
            property bool groupFirst: false
            property bool groupLast: false
            property var cardTone: HubRegistry.cardTone("style")

            readonly property var _values: entry?.options ?? (entry?.optionsFrom ? (Theming[entry.optionsFrom] ?? []).map(r => r.value) : [])
            readonly property var _current: MatusConfig.pathValue(entry?.configKey)
            readonly property int _currentIdx: {
                for (let i = 0; i < _values.length; i++) {
                    if (_values[i] === _current)
                        return i
                }
                return -1
            }

            function _label(v) {
                if (v === undefined || v === null)
                    return ""
                if (Array.isArray(v))
                    return v.length === 0 ? "Default" : "Style " + (_currentIdx + 1)
                const s = String(v)
                return s.charAt(0).toUpperCase() + s.slice(1)
            }

            width: parent ? parent.width : 0
            first: groupFirst
            last: groupLast
            tone: cardTone
            title: entry?.title ?? ""
            subtitle: entry?.subtitle ?? ""
            iconName: entry?.iconName ?? root.navIcon(entry)
            active: true
            onClicked: {
                if (_values.length === 0 || !entry?.configKey)
                    return
                MatusConfig.commitPathValue(entry.configKey, _values[(_currentIdx + 1) % _values.length])
            }

            rightChildren: [
                MatusText {
                    text: optionRow._label(optionRow._current)
                    color: optionRow.cardTone.acc
                    size: Math.round(13 * Theming.fontMultiplier)
                    weight: MatusText.Weight.Medium
                },
                MatusIcon {
                    text: "chevron_right"
                    color: optionRow.cardTone.acc
                    font.pixelSize: Theming.iconSize
                }
            ]
        }
    }

    Component {
        id: navComp

        MatusConnectedRow {
            id: navRow

            property var entry: ({})
            property bool groupFirst: false
            property bool groupLast: false
            property var cardTone: HubRegistry.cardTone("style")

            width: parent ? parent.width : 0
            first: groupFirst
            last: groupLast
            tone: cardTone
            title: entry?.title ?? ""
            subtitle: entry?.subtitle ?? ""
            iconName: entry?.iconName ?? root.navIcon(entry)
            active: true
            onClicked: {
                if (entry?.route)
                    root.hubState.openRoute(entry.route)
            }

            rightChildren: [
                MatusIcon {
                    text: "chevron_right"
                    color: navRow.cardTone.acc
                    font.pixelSize: Theming.iconSize
                }
            ]
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Components

Item {
    id: root

    property string filterText: ""
    property int maxVisibleItems: 8

    property point _lastCursorPos: Qt.point(-1, -1)
    property var _allEntries: []
    property var _filteredEntries: []

    signal closeRequested

    function rebuildAllEntries() {
        var dynSwatch = MatusMatugenService.schemeSwatchFor(MatusConfig.theme.matugenType)
        var list = [
            {
                "id": "dynamic",
                "isDynamic": true,
                "name": "Dynamic",
                "desc": MatusConfig.wallpaper.enabled ? "Colours from wallpaper" : "Wallpaper manager disabled",
                "colors": dynSwatch.length === 3 ? dynSwatch : [Theming.primary, Theming.primaryContainer, Theming.surfaceContainer],
                "disabled": !MatusConfig.wallpaper.enabled
            }
        ]
        var schemes = MatusMatugenService.customSchemes
        for (var i = 0; i < schemes.length; i++) {
            var item = schemes[i]
            var desc = item.description || "Custom colour palette"
            if (item.hasDark && !item.hasLight)
                desc += " · Dark only"
            else if (!item.hasDark && item.hasLight)
                desc += " · Light only"
            var blockedOled = Theming.oledMode && !item.hasDark
            if (blockedOled)
                desc += " · Unavailable in OLED mode"
            list.push({
                "id": item.id,
                "isDynamic": false,
                "name": item.name || item.id,
                "desc": desc,
                "colors": MatusMatugenService.customSwatchFor(item.id),
                "disabled": blockedOled
            })
        }
        _allEntries = list
    }

    function selectUp() {
        if (colourList.count > 0) {
            colourList.decrementCurrentIndex()
            colourList.positionViewAtIndex(colourList.currentIndex, ListView.Contain)
        }
    }

    function selectDown() {
        if (colourList.count > 0) {
            colourList.incrementCurrentIndex()
            colourList.positionViewAtIndex(colourList.currentIndex, ListView.Contain)
        }
    }

    function activateCurrent() {
        if (colourList.currentIndex < 0 || colourList.currentIndex >= _filteredEntries.length)
            return
        applyEntry(_filteredEntries[colourList.currentIndex])
    }

    function applyEntry(entry: var) {
        if (entry.isDynamic === true) {
            if (!MatusMatugenService.selectDynamicSource())
                return
            MatusLogger.log("Launcher", "Colour source: dynamic")
            closeRequested()
            return
        }
        if (MatusMatugenService.selectCustomScheme(entry.id)) {
            MatusLogger.log("Launcher", "Custom colour: " + entry.id)
            closeRequested()
        }
    }

    function updateFiltered() {
        const query = filterText.toLowerCase().trim()
        const src = root._allEntries
        if (query.length === 0) {
            _filteredEntries = src
        } else {
            const out = []
            for (let i = 0; i < src.length; i++) {
                const item = src[i]
                if (item.name.toLowerCase().indexOf(query) !== -1 || item.id.toLowerCase().indexOf(query) !== -1 || item.desc.toLowerCase().indexOf(query) !== -1)
                    out.push(item)
            }
            _filteredEntries = out
        }
        colourScriptModel.values = _filteredEntries
        colourList.currentIndex = _filteredEntries.length > 0 ? 0 : -1
        colourList.positionViewAtIndex(0, ListView.Beginning)
    }

    function refresh() {
        searchDebounceTimer.stop()
        MatusMatugenService.refreshCustomSchemes()
        root.rebuildAllEntries()
        root.updateFiltered()
    }

    function dismiss() {
        searchDebounceTimer.stop()
    }

    implicitHeight: _filteredEntries.length === 0 ? noResultsText.height : colourList.height

    onFilterTextChanged: searchDebounceTimer.restart()
    Component.onCompleted: root.refresh()

    ScriptModel {
        id: colourScriptModel

        objectProp: "id"
        comparisonMode: ObjectComparison.Identity
    }

    Timer {
        id: searchDebounceTimer

        interval: 60
        onTriggered: root.updateFiltered()
    }

    Connections {
        function onCustomSchemesChanged() {
            if (root.visible) {
                root.rebuildAllEntries()
                root.updateFiltered()
            }
        }

        function onSchemePreviewsChanged() {
            if (root.visible) {
                root.rebuildAllEntries()
                root.updateFiltered()
            }
        }

        target: MatusMatugenService
    }

    Connections {
        function onOledModeChanged() {
            if (root.visible) {
                root.rebuildAllEntries()
                root.updateFiltered()
            }
        }

        target: Theming
    }

    Connections {
        function onEnabledChanged() {
            if (root.visible) {
                root.rebuildAllEntries()
                root.updateFiltered()
            }
        }

        target: MatusConfig.wallpaper
    }

    // Colour palette list
    LauncherList {
        id: colourList

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        maxVisibleItems: root.maxVisibleItems
        model: colourScriptModel

        delegate: Item {
            id: colourDelegate

            required property int index
            required property var modelData

            readonly property bool active: modelData.isDynamic === true ? !Theming.isCustomSource : (Theming.isCustomSource && MatusConfig.theme.customScheme === modelData.id)
            readonly property bool disabled: modelData.disabled === true

            width: ListView.view.width
            height: colourList.rowHeight
            opacity: disabled ? Theming.opacityDisabled : 1.0

            ListView.onPooled: colourBg.animateTransitions = false
            ListView.onReused: colourBg.snap()

            // Selection / hover / press background
            LauncherRowBackground {
                id: colourBg

                enabled: !colourDelegate.disabled
                index: colourDelegate.index
                currentIndex: colourList.currentIndex
                hovered: colourMouse.containsMouse
                pressed: colourMouse.pressed
                groupFirst: colourDelegate.index === 0
                groupLast: colourDelegate.index === colourList.count - 1
            }

            MatusColorSwatch {
                id: colourSwatch

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                width: Theming.iconSizeXl
                height: Theming.iconSizeXl
                colors: colourDelegate.modelData.colors
            }

            MatusIcon {
                id: colourCheck

                anchors.right: parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                text: "check"
                visible: colourDelegate.active
                color: colourBg.accentSelected ? Theming.primaryOn : Theming.primary
                font.pixelSize: Theming.iconSizeLg
            }

            Column {
                anchors.left: colourSwatch.right
                anchors.leftMargin: Theming.spacingMd
                anchors.right: colourCheck.visible ? colourCheck.left : parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                MatusText {
                    width: parent.width
                    text: colourDelegate.modelData.name
                    color: colourBg.primaryTextColor
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    elide: Text.ElideRight
                }

                MatusText {
                    width: parent.width
                    text: colourDelegate.modelData.desc
                    color: colourBg.secondaryTextColor
                    size: Theming.fontSizeSmall
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: colourMouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    colourList.currentIndex = colourDelegate.index
                    root.activateCurrent()
                }
                onPositionChanged: function (mouse) {
                    var globalPos = mapToGlobal(mouse.x, mouse.y)
                    if (globalPos.x === root._lastCursorPos.x && globalPos.y === root._lastCursorPos.y)
                        return
                    root._lastCursorPos = globalPos
                    if (colourList.currentIndex !== colourDelegate.index)
                        colourList.currentIndex = colourDelegate.index
                }
            }
        }
    }

    // Empty state
    MatusText {
        id: noResultsText

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: colourList.rowHeight
        visible: root._filteredEntries.length === 0
        text: "No colours found"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeNormal
        weight: MatusText.Weight.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }
}

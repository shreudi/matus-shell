pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Drawers.Launcher
import qs.Modules.Drawers.Launcher.Components

// Launcher apps and commands list view.
Item {
    id: root

    property string filterText: ""
    property int maxVisibleItems: 8
    property bool spotlightMode: false

    property point _lastCursorPos: Qt.point(-1, -1)
    property var _appIndex: []
    property var _defaultAppModel: []
    property var _commandIndex: []
    property var _iconPathCache: ({})
    property var _foundEntries: []
    property var _filteredCommands: []
    property var _unifiedModel: []
    property bool _isCategorized: false
    readonly property bool _commandMode: filterText.length > 0 && filterText.charAt(0) === '>'
    readonly property size _iconDecodeSize: Qt.size(Math.round(Theming.iconSizeXl * Screen.devicePixelRatio), Math.round(Theming.iconSizeXl * Screen.devicePixelRatio))
    readonly property var _appsHeader: ({
            "key": "hdr:apps",
            "header": true,
            "title": "Applications",
            "icon": "apps"
        })
    readonly property var _cmdsHeader: ({
            "key": "hdr:cmds",
            "header": true,
            "title": "Commands",
            "icon": "terminal"
        })

    signal closeRequested
    signal commandActivated(var cmd)

    function _firstSelectable() {
        for (let i = 0; i < _unifiedModel.length; i++) {
            if (!_unifiedModel[i].header)
                return i
        }
        return -1
    }

    function _stepSelectable(dir) {
        const count = _unifiedModel.length
        if (count === 0)
            return
        let idx = list.currentIndex + dir
        while (idx >= 0 && idx < count) {
            if (!_unifiedModel[idx].header) {
                list.currentIndex = idx
                list.positionViewAtIndex(idx, ListView.Contain)
                return
            }
            idx += dir
        }
    }

    function selectUp() {
        _stepSelectable(-1)
    }

    function selectDown() {
        _stepSelectable(1)
    }

    function activateCurrent() {
        const item = _unifiedModel[list.currentIndex]
        if (!item || item.header)
            return
        if (item.kind === "cmd") {
            commandActivated(item.cmd)
            return
        }
        const entry = item.entry
        if (entry) {
            Quickshell.execDetached({
                command: entry.command,
                workingDirectory: entry.workingDirectory || Quickshell.env("HOME")
            })
            MatusTaskbarService.markLaunching(entry.id)
            MatusLogger.log("Launcher", "Launched: " + entry.name)
            closeRequested()
        }
    }

    function _resolveIconPath(iconName) {
        if (!iconName)
            return ""
        const cached = _iconPathCache[iconName]
        if (cached !== undefined)
            return cached
        const resolved = Quickshell.iconPath(iconName, true)
        _iconPathCache[iconName] = resolved
        return resolved
    }

    function _buildAppIndex() {
        const source = DesktopEntries.applications.values
        const idx = []
        const defModel = []
        for (let i = 0; i < source.length; i++) {
            const e = source[i]
            const keywordsStr = e.keywords ? e.keywords.join(" ") : ""
            const row = {
                "key": "app:" + (e.id || i),
                "header": false,
                "kind": "app",
                "name": e.name,
                "subtitle": e.genericName || "",
                "iconName": e.icon || "",
                "iconText": "",
                "entry": e
            }
            idx.push({
                "searchBlob": (e.name + "\0" + (e.genericName || "") + "\0" + keywordsStr).toLowerCase(),
                "row": row
            })
            defModel.push(row)
        }
        _appIndex = idx
        _defaultAppModel = defModel
    }

    function _ensureCommandIndex() {
        if (_commandIndex.length > 0)
            return
        const cmds = LauncherCommands.commands
        const idx = []
        for (let i = 0; i < cmds.length; i++) {
            const c = cmds[i]
            const shorthandsStr = c.shorthands ? c.shorthands.join("\0") : ""
            idx.push({
                "cmd": c,
                "searchBlob": (c.name + "\0" + shorthandsStr).toLowerCase(),
                "row": {
                    "key": "cmd:" + c.name,
                    "header": false,
                    "kind": "cmd",
                    "name": c.name,
                    "subtitle": c.description || "",
                    "iconSource": "",
                    "iconText": c.icon || "",
                    "cmd": c
                }
            })
        }
        _commandIndex = idx
    }

    function _filterApps() {
        if (_appIndex.length === 0)
            _buildAppIndex()
        const query = filterText.toLowerCase().trim()
        const results = []
        const source = _appIndex
        for (let i = 0; i < source.length; i++) {
            if (source[i].searchBlob.indexOf(query) !== -1) {
                results.push(source[i].row)
                if (results.length >= 50)
                    break
            }
        }
        _foundEntries = results
    }

    function _filterCommands() {
        _ensureCommandIndex()
        const query = _commandMode ? filterText.substring(1).toLowerCase().trim() : filterText.toLowerCase().trim()
        const results = []
        const source = _commandIndex
        for (let i = 0; i < source.length; i++) {
            const item = source[i]
            if (!LauncherCommands.isCommandAvailable(item.cmd))
                continue
            if (query.length === 0 || item.searchBlob.indexOf(query) !== -1)
                results.push(item.row)
        }
        _filteredCommands = results
    }

    function _rebuildModel() {
        const m = []
        if (!_commandMode && _foundEntries.length > 0) {
            m.push(_appsHeader)
            for (let i = 0; i < _foundEntries.length; i++)
                m.push(_foundEntries[i])
        }
        if (_filteredCommands.length > 0) {
            m.push(_cmdsHeader)
            for (let i = 0; i < _filteredCommands.length; i++)
                m.push(_filteredCommands[i])
        }
        _isCategorized = true
        _unifiedModel = m
        unifiedScriptModel.values = m
        list.currentIndex = _firstSelectable()
        if (list.currentIndex >= 0)
            list.positionViewAtIndex(0, ListView.Beginning)
    }

    function refresh() {
        searchDebounceTimer.stop()
        if (filterText.trim().length === 0) {
            _filteredCommands = []
            _foundEntries = []
            _isCategorized = false
            if (root.spotlightMode) {
                _unifiedModel = []
                unifiedScriptModel.values = []
                list.currentIndex = -1
                return
            }
            if (_defaultAppModel.length === 0)
                _buildAppIndex()
            _unifiedModel = _defaultAppModel
            unifiedScriptModel.values = _defaultAppModel
            list.currentIndex = _firstSelectable()
            if (list.currentIndex >= 0)
                list.positionViewAtIndex(0, ListView.Beginning)
            return
        }

        _filterApps()
        _filterCommands()
        _rebuildModel()
    }

    function dismiss() {
        searchDebounceTimer.stop()
    }

    onSpotlightModeChanged: root.refresh()
    onFilterTextChanged: {
        if (root.spotlightMode && filterText.trim().length === 0) {
            searchDebounceTimer.stop()
            root.refresh()
            return
        }
        searchDebounceTimer.restart()
    }
    implicitHeight: (_unifiedModel.length === 0 && filterText.length > 0) ? noResultsText.height : list.height

    ScriptModel {
        id: unifiedScriptModel

        objectProp: "key"
        comparisonMode: ObjectComparison.Identity
    }

    // Debounces keystrokes before re-filtering.
    Timer {
        id: searchDebounceTimer

        interval: 60
        onTriggered: root.refresh()
    }

    Connections {
        function onApplicationsChanged() {
            root._appIndex = []
            root._defaultAppModel = []
            if (root.filterText.trim().length === 0)
                root.refresh()
        }

        target: DesktopEntries
    }

    // Categorized results: Applications section, then Commands section.
    LauncherList {
        id: list

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        maxVisibleItems: root.maxVisibleItems
        model: unifiedScriptModel

        delegate: Item {
            id: rowItem

            required property int index
            required property var modelData

            readonly property bool isHeader: Boolean(rowItem.modelData && rowItem.modelData.header)

            width: ListView.view.width
            height: isHeader ? Theming.iconSizeXl : list.rowHeight

            ListView.onPooled: rowBg.animateTransitions = false
            ListView.onReused: rowBg.snap()

            // Section header — app/command group label, non-interactive.
            // Anchored (not layout) so it stays flush with the row content.
            MatusIcon {
                id: headerIcon

                visible: rowItem.isHeader
                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                text: rowItem.isHeader ? (rowItem.modelData.icon || "") : ""
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)
                font.pixelSize: Theming.iconSizeLg
            }

            MatusText {
                visible: rowItem.isHeader
                anchors.left: headerIcon.right
                anchors.leftMargin: Theming.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                text: rowItem.isHeader ? (rowItem.modelData.title || "") : ""
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityNearFull)
                size: Theming.fontSizeSmallie
                weight: MatusText.Weight.DemiBold
            }

            // Shared result row: app icon or command symbol, name, subtitle, and
            // selection/hover tint. Flat anchored layout (no RowLayout/ColumnLayout).
            Item {
                id: row

                readonly property bool isCmd: !rowItem.isHeader && rowItem.modelData && rowItem.modelData.kind === "cmd"
                readonly property string iconSource: !rowItem.isHeader && rowItem.modelData && rowItem.modelData.iconName ? root._resolveIconPath(rowItem.modelData.iconName) : ""
                readonly property string iconText: isCmd ? (rowItem.modelData.iconText || "") : ""
                readonly property string subtitleText: !rowItem.isHeader && rowItem.modelData ? (rowItem.modelData.subtitle || "") : ""
                readonly property bool groupFirst: root._isCategorized && (rowItem.index === 0 || (root._unifiedModel[rowItem.index - 1]?.header === true))
                readonly property bool groupLast: root._isCategorized && (rowItem.index === root._unifiedModel.length - 1 || (root._unifiedModel[rowItem.index + 1]?.header === true))

                visible: !rowItem.isHeader
                anchors.fill: parent

                LauncherRowBackground {
                    id: rowBg

                    index: rowItem.index
                    currentIndex: list.currentIndex
                    hovered: rowMouse.containsMouse
                    pressed: rowMouse.pressed
                    groupFirst: row.groupFirst
                    groupLast: row.groupLast
                }

                Image {
                    id: appIcon

                    anchors.left: parent.left
                    anchors.leftMargin: Theming.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theming.iconSizeXl
                    height: Theming.iconSizeXl
                    source: row.iconSource
                    sourceSize: root._iconDecodeSize
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                    asynchronous: true
                    visible: row.iconSource !== ""
                }

                MatusIcon {
                    id: cmdIcon

                    anchors.left: parent.left
                    anchors.leftMargin: Theming.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.iconText
                    color: rowBg.iconColor
                    font.pixelSize: Theming.iconSizeLg
                    visible: row.iconText !== ""
                }

                Column {
                    anchors.left: row.isCmd ? cmdIcon.right : (row.iconSource !== "" ? appIcon.right : parent.left)
                    anchors.leftMargin: Theming.spacingMd
                    anchors.right: parent.right
                    anchors.rightMargin: Theming.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    MatusText {
                        width: parent.width
                        text: rowItem.modelData ? (rowItem.modelData.name || "") : ""
                        color: rowBg.primaryTextColor
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.DemiBold
                        elide: Text.ElideRight
                    }

                    MatusText {
                        width: parent.width
                        text: row.subtitleText
                        color: rowBg.secondaryTextColor
                        size: Theming.fontSizeSmall
                        elide: Text.ElideRight
                        visible: text.length > 0
                    }
                }

                MouseArea {
                    id: rowMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        list.currentIndex = rowItem.index
                        root.activateCurrent()
                    }
                    onPositionChanged: function (mouse) {
                        const globalPos = mapToGlobal(mouse.x, mouse.y)
                        if (globalPos.x === root._lastCursorPos.x && globalPos.y === root._lastCursorPos.y)
                            return
                        root._lastCursorPos = globalPos
                        if (list.currentIndex !== rowItem.index)
                            list.currentIndex = rowItem.index
                    }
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
        height: list.rowHeight
        visible: root._unifiedModel.length === 0 && root.filterText.length > 0
        text: root._commandMode ? "No commands found" : "No results found"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeNormal
        weight: MatusText.Weight.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }
}

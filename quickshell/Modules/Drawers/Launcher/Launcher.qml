pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Views

Item {
    id: root

    property bool isOpen: false
    property bool spotlightMode: false
    property var decodedImages: ({})
    property string mode: "apps"
    readonly property bool hasContent: _showHints || (_activeItem !== null && _activeItem.implicitHeight > 0)

    property bool _modeSwitching: false
    property var _activeCommand: null
    property string _commandFilterText: ""
    property var _loadersByName: ({})
    readonly property Loader _activeLoader: _loaderFor(root.mode)
    readonly property Item _activeItem: _activeLoader ? _activeLoader.item : null
    readonly property bool _dockAtTop: MatusConfig.bar.position === "bottom"
    readonly property bool _simple: MatusConfig.launcher.style === "simple"
    readonly property bool _searchAtTop: _dockAtTop || spotlightMode
    readonly property bool _showHints: !spotlightMode || _activeCommand !== null || _commandFilterText.trim().length > 0
    readonly property int _contentPad: spotlightMode ? Theming.spacing : Theming.panelPaddingLg
    readonly property int _topMargin: {
        if (spotlightMode)
            return Theming.spacing
        return (_simple && _dockAtTop) ? Theming.spacingMd : Theming.panelPaddingLg
    }
    readonly property int _bottomMargin: spotlightMode ? Theming.spacing : (_dockAtTop ? Theming.spacingMd : Theming.spacing)

    function _loaderFor(name) {
        const target = (name === "commands" || !name) ? "apps" : name
        return _loadersByName[target] || _loadersByName["apps"] || null
    }

    function _forEachLoadedView(fn) {
        for (let i = 0; i < viewRepeater.count; i++) {
            const loader = viewRepeater.itemAt(i)
            if (loader && loader.item)
                fn(loader.item)
        }
    }

    function _cancelAllPending() {
        _forEachLoadedView(function (item) {
            if (item.cancelPending)
                item.cancelPending()
            else if (item.dismiss)
                item.dismiss()
        })
    }

    function _playViewAnims() {
        fieldAnim.reset()
        fieldAnim.start()
        listAnim.reset()
        listAnim.start()
    }

    function _switchToAppsMode() {
        const outgoing = root._activeItem
        const appsLoader = _loaderFor("apps")
        const wasActive = appsLoader ? appsLoader.active : false
        _playViewAnims()
        _modeSwitching = true
        mode = "apps"
        if (outgoing && outgoing.dismiss && (!appsLoader || outgoing !== appsLoader.item))
            outgoing.dismiss()
        searchField.text = ""
        _activeCommand = null
        _commandFilterText = ""
        if (appsLoader)
            appsLoader.active = true
        _modeSwitching = false
        if (wasActive && appsLoader.item && appsLoader.item.refresh)
            appsLoader.item.refresh()
        _cancelAllPending()
    }

    function _switchToCommandMode(cmd, initialText) {
        const outgoing = root._activeItem
        const targetLoader = _loaderFor(cmd.name)
        const wasActive = targetLoader ? targetLoader.active : false
        _playViewAnims()
        _modeSwitching = true
        mode = cmd.name
        if (outgoing && outgoing.dismiss)
            outgoing.dismiss()
        searchField.text = initialText || ""
        _activeCommand = cmd
        _commandFilterText = initialText || ""
        if (targetLoader)
            targetLoader.active = true
        _modeSwitching = false
        if (wasActive && targetLoader.item && targetLoader.item.refresh)
            targetLoader.item.refresh()
        _cancelAllPending()
        MatusLogger.log("Launcher", "Activated command: " + cmd.name)
    }

    function _handleCommandActivated(cmd) {
        if (cmd.action) {
            cmd.action()
            close()
            return
        }
        _switchToCommandMode(cmd, "")
    }

    function open() {
        present("", "")
    }

    // Don't reset content mid-close; present() resets synchronously on next open.
    function close() {
        isOpen = false
        _forEachLoadedView(function (item) {
            if (item.dismiss)
                item.dismiss()
        })
        MatusLogger.log("Launcher", "Closed")
    }

    function toggle() {
        isOpen ? close() : open()
    }

    function toggleCommand(commandName) {
        const cmd = LauncherCommands.byName(commandName)
        if (!cmd) {
            MatusLogger.warn("Launcher", "Unknown command: " + commandName)
            return
        }
        if (!cmd.view) {
            MatusLogger.warn("Launcher", "Command has no view: " + commandName)
            return
        }
        if (isOpen && mode === commandName)
            close()
        else
            present(commandName, "")
    }

    function present(commandName, initialText) {
        if (commandName !== "") {
            const cmd = LauncherCommands.byName(commandName)
            if (cmd && cmd.view)
                _switchToCommandMode(cmd, initialText || "")
        } else {
            _switchToAppsMode()
        }
        isOpen = true
        Qt.callLater(function () {
            forceSearchFocus()
        })
        MatusLogger.log("Launcher", commandName !== "" ? "Opened " + commandName : "Opened")
    }

    function forceSearchFocus() {
        searchField.forceActiveFocus()
    }

    function cycleMode(forward) {
        const modes = LauncherCommands.views.filter(v => v.name === "apps" || LauncherCommands.byName(v.name) !== null).map(v => v.name)
        let currentIdx = modes.indexOf(_activeCommand ? _activeCommand.name : (mode === "commands" ? "apps" : mode))
        if (currentIdx === -1)
            currentIdx = 0
        const nextIdx = (currentIdx + (forward ? 1 : -1) + modes.length) % modes.length
        const nextMode = modes[nextIdx]

        if (nextMode === "apps") {
            _switchToAppsMode()
        } else {
            const cmd = LauncherCommands.byName(nextMode)
            if (cmd && cmd.view)
                _switchToCommandMode(cmd, "")
        }
    }

    function deleteCurrentEntry() {
        if (_activeCommand && root._activeItem && root._activeItem.deleteCurrent) {
            root._activeItem.deleteCurrent()
            return true
        }
        return false
    }

    implicitWidth: {
        let w = Theming.dockPanelWidth - 2 * root._contentPad
        if (root._activeItem && root._activeItem.implicitWidth > w)
            w = root._activeItem.implicitWidth
        return w + 2 * root._contentPad
    }

    implicitHeight: {
        let contentH = 0
        if (root._activeItem && (!root.spotlightMode || root._activeItem.implicitHeight > 0))
            contentH = root._activeItem.implicitHeight + (root._simple ? Theming.spacingLg : Theming.spacingMd)

        const hintsH = root._showHints ? (controlHints.height + Theming.spacing) : 0
        return contentH + searchBar.height + hintsH + root._topMargin + root._bottomMargin
    }

    focus: true

    onIsOpenChanged: {
        if (spotlightMode)
            MatusSoundService.play(isOpen ? MatusSoundService.keys.uiToggleOn : MatusSoundService.keys.uiToggleOff)
        else
            MatusSoundService.playPanel(isOpen)
    }

    // Padded launcher body
    Item {
        id: content

        anchors.fill: parent
        anchors.leftMargin: root._contentPad
        anchors.rightMargin: root._contentPad
        anchors.topMargin: root._topMargin
        anchors.bottomMargin: root._bottomMargin
        focus: true

        // Key hints row
        Row {
            id: controlHints

            visible: root._showHints
            y: content.height - height
            anchors.horizontalCenter: parent.horizontalCenter
            height: 22 * Theming.spacingMultiplier
            spacing: Theming.spacingLg

            KeyHint {
                key: "↑↓"
                label: "Navigate"
            }

            KeyHint {
                visible: root.mode === "wallpaper"
                key: "←→"
                label: "Colour"
            }

            KeyHint {
                visible: root.mode === "clipboard"
                key: "←→"
                label: "Filter"
            }

            KeyHint {
                visible: root.mode === "clipboard"
                key: "Ctrl+P"
                label: "Pin"
            }

            KeyHint {
                visible: root.mode === "clipboard"
                key: "Del"
                label: "Delete"
            }

            KeyHint {
                key: "Enter"
                label: root._activeCommand ? (root.mode === "wallpaper" || root.mode === "scheme" || root.mode === "colours" ? "Apply" : "Copy") : (root.mode === "commands" ? "Select" : "Open")
            }

            KeyHint {
                key: "Tab"
                label: "Switch View"
            }
        }

        // Search bar
        Rectangle {
            id: searchBar

            readonly property int _outerPad: Math.round(6 * Theming.paddingMultiplier)
            readonly property int _iconPad: Math.round(10 * Theming.paddingMultiplier)

            anchors.left: parent.left
            anchors.right: parent.right
            y: root._searchAtTop ? 0 : (content.height - height - Theming.spacing - controlHints.height)
            height: root._simple ? Theming.rowHeightSlim : Math.round(52 * Theming.paddingMultiplier)
            radius: root._simple ? Math.round(10 * Theming.radiusMultiplier) : height / 2
            color: root._simple ? "transparent" : Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            // Mode icon
            MatusIconButton {
                id: searchIcon

                anchors.left: parent.left
                anchors.leftMargin: root._simple ? Theming.spacingSm : searchBar._iconPad
                anchors.verticalCenter: parent.verticalCenter
                clickable: false
                active: !root._simple
                flat: root._simple
                bgColor: root._simple ? "transparent" : Theming.primaryContainer
                iconColor: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary) : Theming.primaryContainerOn
                iconSize: root._simple ? Theming.iconSizeLg : Theming.iconSizeSm
                morphShape: root._activeCommand ? root._activeCommand.shape : LauncherCommands.defaultShape
                iconName: {
                    if (root._activeCommand)
                        return root._activeCommand.icon

                    if (root.mode === "commands")
                        return "terminal"

                    return "search"
                }
            }

            // Input pill
            Rectangle {
                id: inputPill

                anchors.left: searchIcon.right
                anchors.leftMargin: root._simple ? Theming.spacingXs : searchBar._iconPad
                anchors.right: clearBtn.visible ? clearBtn.left : parent.right
                anchors.rightMargin: root._simple ? (clearBtn.visible ? Theming.spacingXs : 0) : (clearBtn.visible ? searchBar._iconPad : searchBar._outerPad)
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: root._simple ? 0 : searchBar._outerPad
                anchors.bottomMargin: root._simple ? 0 : searchBar._outerPad
                radius: root._simple ? Math.round(10 * Theming.radiusMultiplier) : height / 2
                color: root._simple ? "transparent" : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                // Search input
                TextField {
                    id: searchField

                    property int _prevLen: 0

                    anchors.fill: parent
                    clip: true
                    placeholderText: {
                        if (root.mode === "commands")
                            return "Type a command..."

                        if (root._activeCommand && root._activeCommand.placeholder)
                            return root._activeCommand.placeholder

                        return "Search..."
                    }
                    placeholderTextColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                    color: Theming.surfaceOn
                    font.family: Theming.fontFamily
                    font.pixelSize: root._simple ? Theming.fontSizeLarger : Theming.fontSizeNormal
                    font.variableAxes: {
                        const px = root._simple ? Theming.fontSizeLarger : Theming.fontSizeNormal
                        return Theming.fontAxes(px, Theming.fontAxisWeight(root._simple ? "medium" : "demibold"), Theming.fontRoundForSize(px))
                    }
                    verticalAlignment: Text.AlignVCenter
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: root._simple ? Theming.spacingSm : Theming.spacingLg
                    rightPadding: root._simple ? Theming.spacingSm : Theming.spacingLg
                    selectedTextColor: Theming.primaryOn
                    selectionColor: Theming.primary
                    background: null
                    onTextEdited: searchField._prevLen = MatusSoundService.playKeyEdit(searchField._prevLen, searchField.text.length)
                    onTextChanged: {
                        searchField._prevLen = searchField.text.length
                        if (root._modeSwitching)
                            return
                        const text = searchField.text
                        if (root._activeCommand) {
                            root._commandFilterText = text
                            return
                        }
                        const matched = LauncherCommands.matchShorthand(text)
                        if (matched) {
                            root._switchToCommandMode(matched.command, matched.arg)
                            return
                        }

                        root._commandFilterText = text
                        if (text.length > 0 && text.charAt(0) === '>') {
                            if (root.mode !== "commands")
                                root.mode = "commands"
                        } else {
                            if (root.mode !== "apps")
                                root.mode = "apps"
                        }
                    }
                    onAccepted: {
                        if (root._activeItem && root._activeItem.activateCurrent) {
                            root._activeItem.activateCurrent()
                        }
                    }

                    Keys.onUpPressed: function (event) {
                        if (root._activeItem && root._activeItem.selectUp)
                            root._activeItem.selectUp()
                        event.accepted = true
                    }

                    Keys.onDownPressed: function (event) {
                        if (root._activeItem && root._activeItem.selectDown)
                            root._activeItem.selectDown()
                        event.accepted = true
                    }

                    Keys.onLeftPressed: function (event) {
                        if (event.modifiers === Qt.NoModifier && searchField.text.length === 0 && root._activeItem && root._activeItem.cycleSourceIndex)
                            event.accepted = root._activeItem.cycleSourceIndex(-1)
                    }

                    Keys.onRightPressed: function (event) {
                        if (event.modifiers === Qt.NoModifier && searchField.text.length === 0 && root._activeItem && root._activeItem.cycleSourceIndex)
                            event.accepted = root._activeItem.cycleSourceIndex(1)
                    }

                    Keys.onTabPressed: function (event) {
                        root.cycleMode(true)
                        event.accepted = true
                    }

                    Keys.onBacktabPressed: function (event) {
                        root.cycleMode(false)
                        event.accepted = true
                    }

                    Keys.onEscapePressed: function (event) {
                        if (root.mode === "apps") {
                            root.close()
                        } else {
                            root._switchToAppsMode()
                        }
                        event.accepted = true
                    }

                    Keys.onDeletePressed: function (event) {
                        if ((event.modifiers & Qt.ShiftModifier) && root._activeItem && root._activeItem.armOrWipe) {
                            root._activeItem.armOrWipe()
                            event.accepted = true
                            return
                        }
                        event.accepted = root.deleteCurrentEntry()
                    }

                    Keys.onPressed: function (event) {
                        const isShiftDelete = event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)
                        if (!isShiftDelete && event.key !== Qt.Key_Shift && root._activeItem && root._activeItem.disarmWipe)
                            root._activeItem.disarmWipe()

                        if (event.key === Qt.Key_PageUp && root._activeItem && root._activeItem.selectPageUp) {
                            root._activeItem.selectPageUp()
                            event.accepted = true
                            return
                        }
                        if (event.key === Qt.Key_PageDown && root._activeItem && root._activeItem.selectPageDown) {
                            root._activeItem.selectPageDown()
                            event.accepted = true
                            return
                        }
                        if (root.mode === "clipboard" && root._activeItem) {
                            if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier) && root._activeItem.togglePinCurrent) {
                                root._activeItem.togglePinCurrent()
                                event.accepted = true
                                return
                            }
                            if ((event.modifiers & Qt.AltModifier) && root._activeItem.setFilter) {
                                const idx = event.key - Qt.Key_1
                                if (idx >= 0 && idx < 5) {
                                    event.accepted = root._activeItem.setFilter(idx)
                                    return
                                }
                            }
                        }
                    }
                }
            }

            // Clipboard clear all button
            MatusIconButton {
                id: clearBtn

                anchors.right: parent.right
                anchors.rightMargin: root._simple ? Theming.spacingSm : searchBar._iconPad
                anchors.verticalCenter: parent.verticalCenter
                visible: root.mode === "clipboard"
                flat: root._simple
                restShape: MaterialShape.Shape.Square
                morphShape: MaterialShape.Shape.SoftBurst
                iconColor: root._simple ? Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary) : Theming.primaryContainerOn
                bgColor: root._simple ? "transparent" : Theming.primaryContainer
                iconName: "clear_all"
                onClicked: {
                    if (root._activeItem && root._activeItem.clearAll)
                        root._activeItem.clearAll()
                    searchField.forceActiveFocus()
                }
            }

            PopAnim {
                id: fieldAnim

                target: searchBar
                delayBase: 0
            }
        }

        MatusDivider {
            visible: root._simple && root._activeItem !== null && root._activeItem.implicitHeight > 0
            anchors.left: parent.left
            anchors.right: parent.right
            y: root._searchAtTop ? (searchBar.y + searchBar.height + Math.round(Theming.spacingLg / 2)) : (searchBar.y - Math.round(Theming.spacingLg / 2))
        }

        // Active view container
        Item {
            id: viewContainer

            anchors.left: parent.left
            anchors.right: parent.right
            y: {
                const gap = root._simple ? Theming.spacingLg : Theming.spacingMd
                return root._searchAtTop ? (searchBar.y + searchBar.height + gap) : (searchBar.y - gap - height)
            }
            height: root._activeItem ? root._activeItem.implicitHeight : 0
            transform: Translate {
                id: listTranslate

                x: Math.round(20 * Theming.fontMultiplier)
            }

            Repeater {
                id: viewRepeater

                model: LauncherCommands.views

                onItemAdded: (index, item) => {
                    const desc = LauncherCommands.views[index]
                    if (!desc)
                        return
                    const next = Object.assign({}, root._loadersByName)
                    next[desc.name] = item
                    root._loadersByName = next
                }

                onItemRemoved: (index, item) => {
                    const next = Object.assign({}, root._loadersByName)
                    let changed = false
                    for (const key in next) {
                        if (next[key] === item) {
                            delete next[key]
                            changed = true
                        }
                    }
                    if (changed)
                        root._loadersByName = next
                }

                delegate: ViewLoader {
                    required property var modelData

                    viewName: modelData.name
                    active: !!modelData.eager
                    sourceComponent: modelData.view
                }
            }

            SlideAnim {
                id: listAnim

                target: viewContainer
                slide: listTranslate
                offset: Math.round(20 * Theming.fontMultiplier)
                delayBase: 60
            }
        }
    }

    component ViewLoader: Loader {
        id: vLoader

        property string viewName: ""

        anchors.fill: parent
        active: false
        visible: root._activeLoader === vLoader && active && item !== null

        onLoaded: {
            item.filterText = Qt.binding(function () {
                return root._commandFilterText
            })
            if (item.commandActivated) {
                item.commandActivated.connect(function (cmd) {
                    root._handleCommandActivated(cmd)
                })
            }
            if (typeof item.launcher !== "undefined")
                item.launcher = root
            if (typeof item.spotlightMode !== "undefined") {
                item.spotlightMode = Qt.binding(function () {
                    return root.spotlightMode
                })
            }
            item.closeRequested.connect(root.close)
            if (item.refresh)
                item.refresh()
        }
    }

    component KeyHint: Row {
        id: hint

        required property string key
        required property string label

        spacing: Theming.spacingSm
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            width: keyLabel.implicitWidth + Theming.spacing
            height: keyLabel.implicitHeight + Math.round(2 * Theming.paddingMultiplier)
            radius: Theming.radiusTrack
            color: Theming.withAlpha(Theming.surfaceOn, 0.06)
            anchors.verticalCenter: parent.verticalCenter

            MatusText {
                id: keyLabel

                anchors.centerIn: parent
                text: hint.key
                family: Theming.fontFamilyMono
                size: Theming.fontSizeSmallest
                weight: MatusText.Weight.DemiBold
                color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            }
        }

        MatusText {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
            size: Theming.fontSizeSmaller
            weight: MatusText.Weight.Medium
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        }
    }
}

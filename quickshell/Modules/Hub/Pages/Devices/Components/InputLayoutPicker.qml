pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Multi-layout keyboard selector (up to 4 layouts) with an inline searchable XKB picker.
MatusConnectedRect {
    id: root

    property var activeLayouts: ["us"]
    property var availableLayouts: []
    property bool loading: false

    readonly property var _layouts: (root.activeLayouts && root.activeLayouts.length > 0) ? root.activeLayouts : ["us"]
    readonly property bool _canAdd: root._layouts.length < 4
    readonly property bool _canRemove: root._layouts.length > 1

    property bool _pickerOpen: false
    property string _searchQuery: ""
    property var _filteredLayouts: []

    signal layoutsChanged(var nextLayouts)

    function _layoutName(code: string): string {
        if (!code)
            return ""
        const src = root.availableLayouts || []
        for (let i = 0; i < src.length; i++) {
            if (src[i] && src[i].code === code)
                return src[i].name || code
        }
        return code.toUpperCase()
    }

    function _removeAt(index: int): void {
        if (!root._canRemove)
            return
        const next = root._layouts.slice()
        next.splice(index, 1)
        root.layoutsChanged(next)
    }

    function _addLayout(code: string): void {
        if (!code || !root._canAdd)
            return
        if (root._layouts.indexOf(code) !== -1)
            return
        const next = root._layouts.slice()
        next.push(code)
        root._pickerOpen = false
        root._searchQuery = ""
        searchInput.text = ""
        searchTimer.stop()
        root._updateFilter()
        root.layoutsChanged(next)
    }

    function _updateFilter(): void {
        const query = (root._searchQuery || "").toLowerCase().trim()
        const src = root.availableLayouts || []
        const active = root._layouts
        const out = []
        for (let i = 0; i < src.length; i++) {
            const item = src[i]
            if (!item || !item.code)
                continue
            if (active.indexOf(item.code) !== -1)
                continue
            if (query !== "") {
                const nameLower = (item.name || "").toLowerCase()
                const codeLower = item.code.toLowerCase()
                if (nameLower.indexOf(query) === -1 && codeLower.indexOf(query) === -1)
                    continue
            }
            out.push(item)
            if (out.length >= 40)
                break
        }
        root._filteredLayouts = out
    }

    implicitHeight: contentCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

    onActiveLayoutsChanged: {
        if (root._pickerOpen)
            root._updateFilter()
    }
    onAvailableLayoutsChanged: {
        if (root._pickerOpen)
            root._updateFilter()
    }

    Timer {
        id: searchTimer

        interval: 60
        repeat: false
        onTriggered: root._updateFilter()
    }

    ColumnLayout {
        id: contentCol

        anchors.fill: parent
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "keyboard"
            shape: MaterialShape.Shape.Cookie9Sided
            title: "Layouts"
            subtitle: "Add up to 4 base keyboard layouts"
            tone: root.effTone
        }

        // Active layout chips and + Add trigger
        Flow {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theming.spacingMultiplier)

            Repeater {
                model: root._layouts

                Rectangle {
                    id: layoutChip

                    required property string modelData
                    required property int index

                    readonly property int _padLeft: Math.round(16 * Theming.paddingMultiplier)
                    readonly property int _padRight: Math.round((root._canRemove ? 10 : 16) * Theming.paddingMultiplier)

                    implicitHeight: addBtn.implicitHeight > 0 ? addBtn.implicitHeight : Math.round(36 * Theming.paddingMultiplier)
                    implicitWidth: chipRow.implicitWidth + _padLeft + _padRight
                    radius: height / 2
                    color: root.effTone.acc

                    RowLayout {
                        id: chipRow

                        anchors.fill: parent
                        anchors.leftMargin: layoutChip._padLeft
                        anchors.rightMargin: layoutChip._padRight
                        spacing: Math.round(4 * Theming.spacingMultiplier)

                        MatusText {
                            Layout.alignment: Qt.AlignVCenter
                            verticalAlignment: Text.AlignVCenter
                            text: root._layoutName(layoutChip.modelData)
                            color: root.effTone.accOn
                            size: Math.round(13 * Theming.fontMultiplier)
                            weight: MatusText.Weight.DemiBold
                        }

                        MatusIconButton {
                            visible: root._canRemove
                            Layout.alignment: Qt.AlignVCenter
                            flat: true
                            buttonSize: Math.round(20 * Theming.paddingMultiplier)
                            iconSize: Math.round(14 * Theming.fontMultiplier)
                            iconName: "close"
                            iconColor: root.effTone.accOn
                            opacity: Theming.opacityNearFull
                            onClicked: root._removeAt(layoutChip.index)
                        }
                    }
                }
            }

            MatusButton {
                id: addBtn

                visible: root._canAdd
                text: root._pickerOpen ? "Close" : "Add"
                iconName: root._pickerOpen ? "close" : "add"
                size: MatusButton.Size.S
                tone: root.effTone
                onClicked: {
                    root._pickerOpen = !root._pickerOpen
                    if (root._pickerOpen) {
                        root._searchQuery = ""
                        searchInput.text = ""
                        searchTimer.stop()
                        root._updateFilter()
                    }
                }
            }
        }

        // Inline searchable layout picker
        Rectangle {
            visible: root._pickerOpen && root._canAdd
            Layout.fillWidth: true
            implicitHeight: pickerCol.implicitHeight + Math.round(20 * Theming.paddingMultiplier)
            radius: Math.round(16 * Theming.radiusMultiplier)
            color: root.effTone.well

            ColumnLayout {
                id: pickerCol

                anchors.fill: parent
                anchors.margins: Math.round(10 * Theming.paddingMultiplier)
                spacing: Math.round(8 * Theming.spacingMultiplier)

                StyledTextInput {
                    id: searchInput

                    Layout.fillWidth: true
                    tone: root.effTone
                    iconName: "search"
                    placeholderText: "Search layouts by name or code…"
                    text: root._searchQuery
                    onTextEdited: val => {
                        root._searchQuery = val
                        searchTimer.restart()
                    }
                }

                ListView {
                    id: resultsList

                    visible: root._filteredLayouts.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(Math.round(220 * Theming.paddingMultiplier), Math.max(Math.round(44 * Theming.paddingMultiplier), resultsList.contentHeight))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: Math.round(4 * Theming.spacingMultiplier)
                    model: ScriptModel {
                        objectProp: "code"
                        values: root._filteredLayouts
                    }
                    delegate: Rectangle {
                        id: resultRow

                        required property var modelData

                        width: resultsList.width
                        height: Math.round(38 * Theming.paddingMultiplier)
                        radius: Math.round(10 * Theming.radiusMultiplier)
                        color: resultArea.containsPress ? Theming.withAlpha(root.effTone.on, Theming.opacityPress) : (resultArea.containsMouse ? Theming.withAlpha(root.effTone.on, Theming.opacityHover) : "transparent")

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(12 * Theming.paddingMultiplier)
                            anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
                            spacing: Math.round(8 * Theming.spacingMultiplier)

                            MatusText {
                                Layout.fillWidth: true
                                text: resultRow.modelData.name || resultRow.modelData.code
                                color: root.effTone.on
                                size: Math.round(13 * Theming.fontMultiplier)
                                weight: MatusText.Weight.Medium
                                elide: Text.ElideRight
                            }

                            MatusText {
                                text: resultRow.modelData.code
                                color: root.effTone.onVariant
                                size: Math.round(11 * Theming.fontMultiplier)
                                font.family: Theming.fontFamilyMono
                            }
                        }

                        MouseArea {
                            id: resultArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root._addLayout(resultRow.modelData.code)
                        }
                    }

                    MatusTrackpadWheel {
                        flickable: resultsList
                    }
                }

                MatusText {
                    visible: root._filteredLayouts.length === 0
                    Layout.fillWidth: true
                    text: root.loading ? "Loading keyboard layouts…" : "No matching keyboard layouts."
                    color: root.effTone.onVariant
                    size: Math.round(12 * Theming.fontMultiplier)
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Components

// Matugen scheme type picker view.
Item {
    id: root

    property string filterText: ""
    property int maxVisibleItems: 8

    property point _lastCursorPos: Qt.point(-1, -1)
    property var _filteredSchemes: _schemeTypes
    readonly property var _schemeTypes: [
        {
            "value": "scheme-tonal-spot",
            "text": "Tonal spot",
            "desc": "Default for Material theme colours. A pastel palette.",
            "colors": ["#A8C8FF", "#0B57D0", "#1D2024"]
        },
        {
            "value": "scheme-content",
            "text": "Content",
            "desc": "Almost identical to fidelity.",
            "colors": ["#FFB59A", "#8F4C38", "#221A17"]
        },
        {
            "value": "scheme-expressive",
            "text": "Expressive",
            "desc": "A medium chroma palette with a hue shift from the seed.",
            "colors": ["#FFB1C0", "#8E4957", "#231920"]
        },
        {
            "value": "scheme-fidelity",
            "text": "Fidelity",
            "desc": "Matches the seed colour, even when very bright.",
            "colors": ["#AFC9FF", "#3A6EA5", "#1A2028"]
        },
        {
            "value": "scheme-fruit-salad",
            "text": "Fruit salad",
            "desc": "A playful theme - the seed hue does not appear.",
            "colors": ["#FFC0AE", "#98402F", "#241A16"]
        },
        {
            "value": "scheme-monochrome",
            "text": "Monochrome",
            "desc": "A grayscale palette with no chroma.",
            "colors": ["#E2E2E5", "#5A5B5E", "#1E2021"]
        },
        {
            "value": "scheme-neutral",
            "text": "Neutral",
            "desc": "A calm, low-chroma palette.",
            "colors": ["#BCC8DC", "#5B5E67", "#1B2025"]
        },
        {
            "value": "scheme-rainbow",
            "text": "Rainbow",
            "desc": "A playful theme - the seed hue does not appear.",
            "colors": ["#FFB4AB", "#633B48", "#211518"]
        },
        {
            "value": "scheme-vibrant",
            "text": "Vibrant",
            "desc": "A high chroma palette - primary at maximum chroma.",
            "colors": ["#CFBCFF", "#4F378B", "#201B2E"]
        },
        {
            "value": "scheme-smart",
            "text": "Smart",
            "desc": "Lets matugen pick the best fit for the wallpaper.",
            "colors": ["#4285F4", "#174EA6", "#1D2024"]
        }
    ]

    signal closeRequested

    function selectUp() {
        if (schemeList.count > 0) {
            schemeList.decrementCurrentIndex()
            schemeList.positionViewAtIndex(schemeList.currentIndex, ListView.Contain)
        }
    }

    function selectDown() {
        if (schemeList.count > 0) {
            schemeList.incrementCurrentIndex()
            schemeList.positionViewAtIndex(schemeList.currentIndex, ListView.Contain)
        }
    }

    function activateCurrent() {
        if (schemeList.currentIndex < 0 || schemeList.currentIndex >= _filteredSchemes.length)
            return
        _applyScheme(_filteredSchemes[schemeList.currentIndex])
    }

    function _applyScheme(t) {
        MatusConfig.theme.matugenType = t.value
        MatusLogger.log("Launcher", "Scheme type: " + t.value)
        Theming.recolorRequested()
        closeRequested()
    }

    function _updateFiltered() {
        const query = filterText.toLowerCase().trim()
        _filteredSchemes = query.length === 0 ? _schemeTypes : _schemeTypes.filter(function (t) {
            return t.text.toLowerCase().indexOf(query) !== -1 || t.value.indexOf(query) !== -1
        })
        schemeScriptModel.values = _filteredSchemes
        schemeList.currentIndex = _filteredSchemes.length > 0 ? 0 : -1
        schemeList.positionViewAtIndex(0, ListView.Beginning)
    }

    function refresh() {
        searchDebounceTimer.stop()
        root._updateFiltered()
    }

    function dismiss() {
        searchDebounceTimer.stop()
    }

    onFilterTextChanged: searchDebounceTimer.restart()
    Component.onCompleted: {
        MatusMatugenService.ensureSchemePreviews()
        schemeScriptModel.values = _filteredSchemes
    }

    implicitHeight: _filteredSchemes.length === 0 ? noResultsText.height : schemeList.height

    ScriptModel {
        id: schemeScriptModel

        objectProp: "value"
        comparisonMode: ObjectComparison.Identity
    }

    Timer {
        id: searchDebounceTimer

        interval: 60
        onTriggered: root._updateFiltered()
    }

    // Scheme list
    LauncherList {
        id: schemeList

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        maxVisibleItems: root.maxVisibleItems
        model: schemeScriptModel

        delegate: Item {
            id: schemeDelegate

            required property int index
            required property var modelData

            readonly property bool active: MatusConfig.theme.matugenType === modelData.value
            // Reactive on schemePreviews so rows swap to live trios once the
            // daemon's dry-run batch lands.
            readonly property var swatch: {
                var _dep = MatusMatugenService.schemePreviews
                var s = MatusMatugenService.schemeSwatchFor(modelData.value)
                return s.length === 3 ? s : modelData.colors
            }

            width: ListView.view.width
            height: schemeList.rowHeight

            ListView.onPooled: schemeBg.animateTransitions = false
            ListView.onReused: schemeBg.snap()

            // Selection / hover / press background.
            LauncherRowBackground {
                id: schemeBg

                index: schemeDelegate.index
                currentIndex: schemeList.currentIndex
                hovered: schemeMouse.containsMouse
                pressed: schemeMouse.pressed
                groupFirst: schemeDelegate.index === 0
                groupLast: schemeDelegate.index === schemeList.count - 1
            }

            MatusColorSwatch {
                id: schemeSwatch

                anchors.left: parent.left
                anchors.leftMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                colors: schemeDelegate.swatch
                width: Theming.iconSizeXl
                height: width
            }

            MatusIcon {
                id: schemeCheck

                anchors.right: parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                text: "check"
                visible: schemeDelegate.active
                color: schemeBg.accentSelected ? Theming.primaryOn : Theming.primary
                font.pixelSize: Theming.iconSizeLg
            }

            Column {
                anchors.left: schemeSwatch.right
                anchors.leftMargin: Theming.spacingMd
                anchors.right: schemeCheck.visible ? schemeCheck.left : parent.right
                anchors.rightMargin: Theming.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                MatusText {
                    width: parent.width
                    text: schemeDelegate.modelData.text
                    color: schemeBg.primaryTextColor
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    elide: Text.ElideRight
                }

                MatusText {
                    width: parent.width
                    text: schemeDelegate.modelData.desc
                    color: schemeBg.secondaryTextColor
                    size: Theming.fontSizeSmall
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: schemeMouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    schemeList.currentIndex = schemeDelegate.index
                    root.activateCurrent()
                }
                onPositionChanged: function (mouse) {
                    const globalPos = mapToGlobal(mouse.x, mouse.y)
                    if (globalPos.x === root._lastCursorPos.x && globalPos.y === root._lastCursorPos.y)
                        return
                    root._lastCursorPos = globalPos
                    if (schemeList.currentIndex !== schemeDelegate.index)
                        schemeList.currentIndex = schemeDelegate.index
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
        height: schemeList.rowHeight
        visible: root._filteredSchemes.length === 0
        text: "No schemes found"
        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
        size: Theming.fontSizeNormal
        weight: MatusText.Weight.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }
}

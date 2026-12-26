pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Left hero sidebar for the opened Chapter view with subpage navigation
ColumnLayout {
    id: root

    required property string chapterSlug
    required property HubState hubState

    readonly property var ch: HubRegistry.chapterBySlug(root.chapterSlug) ?? ({})
    readonly property var tone: HubRegistry.toneFor(root.chapterSlug)
    readonly property int _activeSubIdx: root.hubState.currentSubPageSlug !== "" ? HubRegistry.subPageIndex(root.chapterSlug, root.hubState.currentSubPageSlug) : -1

    // Collapsible category buckets — derived from optional `group` tags on subpages.
    // Chapters without tags get one implicit unlabelled group and render exactly as before.
    readonly property var _groups: {
        const subs = root.ch.subpages ?? []
        let tagged = false
        for (let i = 0; i < subs.length; i++) {
            if (subs[i].group) {
                tagged = true
                break
            }
        }
        if (!tagged)
            return [
                {
                    name: "",
                    items: subs
                }
            ]
        const out = []
        const byName = {}
        for (let i = 0; i < subs.length; i++) {
            const g = subs[i].group ?? ""
            if (!(g in byName)) {
                byName[g] = {
                    name: g,
                    start: i,
                    items: []
                }
                out.push(byName[g])
            }
            byName[g].items.push(subs[i])
        }
        return out
    }

    property var _collapsedIds: ({})
    // Chapter uses labelled category groups (vs one implicit untagged list)
    readonly property bool _grouped: root._groups.length > 0 && root._groups[0].name !== ""
    readonly property bool _hasOverview: root.ch.hasOverview !== false

    onChapterSlugChanged: root._collapsedIds = ({})

    Layout.fillHeight: true
    Layout.fillWidth: false
    spacing: Math.round(14 * Theming.spacingMultiplier)

    // Top Hero: Giant Number + Shape Icon Badge
    RowLayout {
        id: heroRow

        Layout.fillWidth: true
        spacing: Math.round(12 * Theming.spacingMultiplier)

        MatusText {
            text: root.ch.number ?? ""
            color: root.tone.acc
            size: Math.round(100 * Theming.fontMultiplier)
            weight: MatusText.Weight.Bold
        }

        Item {
            Layout.fillWidth: true
        }

        MaterialShapeIcon {
            restShape: root.ch.shape ?? MaterialShape.Shape.Flower
            iconName: root.ch.iconName ?? "settings"
            iconSize: Math.round(30 * Theming.fontMultiplier)
            padding: Math.round(14 * Theming.paddingMultiplier)
            containerColor: root.tone.acc
            iconColor: root.tone.accOn
            Layout.alignment: Qt.AlignVCenter
        }
    }

    // Chapter Title
    MatusText {
        id: titleText

        Layout.fillWidth: true
        text: root.ch.name ?? ""
        color: root.tone.on
        size: Math.round(26 * Theming.fontMultiplier)
        weight: MatusText.Weight.Bold
        elide: Text.ElideRight
    }

    // Chapter Description
    MatusText {
        id: descText

        Layout.fillWidth: true
        text: root.ch.desc ?? ""
        color: root.tone.on
        opacity: 0.85
        size: Math.round(14 * Theming.fontMultiplier)
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }

    // "In this chapter" section label
    MatusText {
        id: sectionLabel

        text: "In this chapter"
        color: root.tone.on
        opacity: 0.75
        size: Math.round(13 * Theming.fontMultiplier)
        weight: MatusText.Weight.DemiBold
    }

    // Subpage Navigation Pills
    MatusFadeFlickable {
        id: subpagesFlickable

        readonly property real _topItemsHeight: heroRow.implicitHeight + titleText.implicitHeight + descText.implicitHeight + sectionLabel.implicitHeight + (root.spacing * 4)
        readonly property real _availableHeight: root.height > 0 ? Math.max(0, root.height - _topItemsHeight - root.spacing) : subpagesCol.implicitHeight

        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: Math.min(subpagesCol.implicitHeight, _availableHeight)
        Layout.maximumHeight: _availableHeight
        contentWidth: width
        contentHeight: subpagesCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: subpagesCol

            property int pressedSubIdx: -1

            x: Math.round(6 * Theming.paddingMultiplier)
            width: subpagesFlickable.width - (x * 2)
            spacing: Math.round(4 * Theming.spacingMultiplier)
            topPadding: Math.round(4 * Theming.paddingMultiplier)
            bottomPadding: Math.round(8 * Theming.paddingMultiplier)

            // Overview pill — chains into the subpage list when the chapter has
            // no group tags; standalone above labelled category groups otherwise
            ChapterNavPill {
                visible: root._hasOverview
                subIdx: -1
                isFirst: true
                isLast: root._grouped || (root.ch.subpages ?? []).length === 0
                isActive: root._activeSubIdx === -1
                prevIsActive: false
                nextIsActive: !root._grouped && root._activeSubIdx === 0
                prevIsPressed: false
                nextIsPressed: !root._grouped && subpagesCol.pressedSubIdx === 0

                iconName: root.ch.iconName ?? "dashboard"
                title: root.ch.overviewTitle ?? "Overview"

                onClicked: root.hubState.openRoute(root.chapterSlug)
            }

            // Collapsible category groups
            Repeater {
                id: groupRepeater

                model: root._groups

                delegate: Column {
                    id: groupDelegate

                    required property var modelData

                    readonly property string _groupId: modelData.name ?? ""
                    readonly property bool _collapsible: _groupId !== ""
                    readonly property bool _expanded: !_collapsible || !(root._collapsedIds[_groupId] === true)
                    readonly property int _startSubIdx: modelData.start ?? 0
                    readonly property int _itemCount: modelData.items ? modelData.items.length : 0
                    readonly property bool _containsActive: root._activeSubIdx >= _startSubIdx && root._activeSubIdx < _startSubIdx + _itemCount

                    function setCollapsed(collapsed) {
                        if (!groupDelegate._collapsible)
                            return
                        const next = Object.assign({}, root._collapsedIds)
                        if (collapsed)
                            next[groupDelegate._groupId] = true
                        else
                            delete next[groupDelegate._groupId]
                        root._collapsedIds = next
                    }

                    width: subpagesCol.width
                    spacing: Math.round(4 * Theming.spacingMultiplier)

                    // Navigating into a page of this group always reveals it
                    on_ContainsActiveChanged: {
                        if (_containsActive)
                            groupDelegate.setCollapsed(false)
                    }
                    Component.onCompleted: {
                        if (_containsActive)
                            groupDelegate.setCollapsed(false)
                    }

                    // Group header — click to collapse/expand
                    Item {
                        id: groupHeader

                        readonly property real _hoverOpacity: headerMouse.containsMouse ? Theming.opacityNearFull : Theming.opacityHint

                        visible: groupDelegate._collapsible
                        width: parent.width
                        height: visible ? Math.round(30 * Theming.paddingMultiplier) : 0

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
                            anchors.rightMargin: Math.round(10 * Theming.paddingMultiplier)
                            spacing: Math.round(4 * Theming.spacingMultiplier)

                            MatusText {
                                Layout.fillWidth: true
                                text: groupDelegate._groupId
                                color: root.tone.on
                                opacity: groupHeader._hoverOpacity
                                size: Math.round(12 * Theming.fontMultiplier)
                                weight: MatusText.Weight.DemiBold
                                elide: Text.ElideRight

                                Behavior on opacity {
                                    MatusAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }

                            MatusIcon {
                                text: "keyboard_arrow_down"
                                color: root.tone.on
                                opacity: groupHeader._hoverOpacity
                                font.pixelSize: Math.round(18 * Theming.fontMultiplier)
                                rotation: groupDelegate._expanded ? 0 : -90

                                Behavior on rotation {
                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }

                                Behavior on opacity {
                                    MatusAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: headerMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                MatusSoundService.playUi("ui-click")
                                groupDelegate.setCollapsed(groupDelegate._expanded)
                            }
                        }
                    }

                    // Collapsed groups clip their pills away; pills stay instantiated
                    Item {
                        width: parent.width
                        height: groupDelegate._expanded ? groupPillsCol.implicitHeight : 0
                        clip: !groupDelegate._expanded || height < groupPillsCol.implicitHeight

                        Behavior on height {
                            MatusAnim {
                                type: MatusAnim.Standard
                            }
                        }

                        Column {
                            id: groupPillsCol

                            anchors.top: parent.top
                            width: parent.width
                            spacing: Math.round(4 * Theming.spacingMultiplier)

                            Repeater {
                                id: groupPillRepeater

                                model: groupDelegate.modelData.items ?? []

                                delegate: ChapterNavPill {
                                    required property var modelData
                                    required property int index

                                    subIdx: groupDelegate._startSubIdx + index

                                    isFirst: index === 0 && (groupDelegate._groupId !== "" || !root._hasOverview || root._activeSubIdx === -1)
                                    isLast: index === (groupDelegate._itemCount - 1)
                                    isActive: root._activeSubIdx === subIdx
                                    prevIsActive: index > 0 && root._activeSubIdx === (subIdx - 1)
                                    nextIsActive: index < (groupDelegate._itemCount - 1) && root._activeSubIdx === (subIdx + 1)
                                    prevIsPressed: index > 0 && subpagesCol.pressedSubIdx === (subIdx - 1)
                                    nextIsPressed: index < (groupDelegate._itemCount - 1) && subpagesCol.pressedSubIdx === (subIdx + 1)

                                    iconName: modelData.iconName ?? "folder"
                                    title: modelData.title ?? ""

                                    onIsPressedChanged: {
                                        if (isPressed) {
                                            subpagesCol.pressedSubIdx = subIdx
                                        } else if (subpagesCol.pressedSubIdx === subIdx) {
                                            subpagesCol.pressedSubIdx = -1
                                        }
                                    }
                                    onClicked: root.hubState.openRoute(modelData.slug)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Bottom Spacer: absorbs remaining vertical space when subpages are few, keeping navigation top-aligned
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
    }

    component ChapterNavPill: Item {
        id: pillRoot

        required property int subIdx
        required property bool isFirst
        required property bool isLast
        required property bool isActive
        required property bool prevIsActive
        required property bool nextIsActive
        required property bool prevIsPressed
        required property bool nextIsPressed
        required property string iconName
        required property string title

        readonly property bool isPressed: pillMouse.pressed

        readonly property real _rFull: Math.round(pillRoot.height / 2)
        readonly property real _rLarge: Theming.radiusLg
        readonly property real _rSmall: Math.round(4 * Theming.radiusMultiplier)

        readonly property bool _roundTop: pillRoot.isActive || pillRoot.isPressed || pillRoot.prevIsActive || pillRoot.prevIsPressed
        readonly property bool _roundBottom: pillRoot.isActive || pillRoot.isPressed || pillRoot.nextIsActive || pillRoot.nextIsPressed

        readonly property real _topLeftRadius: _roundTop ? _rFull : (pillRoot.isFirst ? _rLarge : _rSmall)
        readonly property real _topRightRadius: _roundTop ? _rFull : (pillRoot.isFirst ? _rLarge : _rSmall)
        readonly property real _bottomLeftRadius: _roundBottom ? _rFull : (pillRoot.isLast ? _rLarge : _rSmall)
        readonly property real _bottomRightRadius: _roundBottom ? _rFull : (pillRoot.isLast ? _rLarge : _rSmall)

        signal clicked

        width: subpagesCol.width
        height: Theming.rowHeight
        implicitWidth: subpagesCol.width
        implicitHeight: Theming.rowHeight

        scale: pillRoot.isPressed ? 0.95 : (pillMouse.containsMouse ? 1.03 : 1.0)
        z: (pillMouse.containsMouse || pillRoot.isPressed) ? 1 : 0
        transformOrigin: Item.Center

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Rectangle {
            id: pillBg

            anchors.fill: parent
            antialiasing: true

            topLeftRadius: pillRoot._topLeftRadius
            topRightRadius: pillRoot._topRightRadius
            bottomLeftRadius: pillRoot._bottomLeftRadius
            bottomRightRadius: pillRoot._bottomRightRadius

            color: pillRoot.isActive ? root.tone.acc : root.tone.row

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on topLeftRadius {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on topRightRadius {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on bottomLeftRadius {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on bottomRightRadius {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        // Neutral surfaceOn hover overlay
        Rectangle {
            id: hoverOverlay

            anchors.fill: parent
            antialiasing: true

            topLeftRadius: pillBg.topLeftRadius
            topRightRadius: pillBg.topRightRadius
            bottomLeftRadius: pillBg.bottomLeftRadius
            bottomRightRadius: pillBg.bottomRightRadius

            color: Theming.withAlpha(pillRoot.isActive ? root.tone.accOn : root.tone.on, Theming.opacityHover)
            visible: pillMouse.containsMouse

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Click ripple
        MatusRipple {
            id: ripple

            anchors.fill: parent
            topLeftRadius: pillBg.topLeftRadius
            topRightRadius: pillBg.topRightRadius
            bottomLeftRadius: pillBg.bottomLeftRadius
            bottomRightRadius: pillBg.bottomRightRadius
            clip: true
            rippleColor: pillRoot.isActive ? root.tone.accOn : root.tone.acc
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
            spacing: Math.round(12 * Theming.spacingMultiplier)

            MatusIcon {
                text: pillRoot.iconName
                fill: pillRoot.isActive ? 1.0 : 0.0
                font.pixelSize: Math.round(18 * Theming.fontMultiplier)
                color: pillRoot.isActive ? root.tone.accOn : root.tone.on
                Layout.alignment: Qt.AlignVCenter

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on fill {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusText {
                Layout.fillWidth: true
                text: pillRoot.title
                color: pillRoot.isActive ? root.tone.accOn : root.tone.on
                size: Math.round(14 * Theming.fontMultiplier)
                weight: pillRoot.isActive ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                elide: Text.ElideRight

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        MouseArea {
            id: pillMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: function (mouse) {
                ripple.triggerRipple(mouse.x, mouse.y)
            }
            onClicked: {
                MatusSoundService.playUi("ui-nav")
                pillRoot.clicked()
            }
        }
    }
}

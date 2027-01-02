pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Segmented tab strip with M3 shape-backed icon backdrops and dual-speed trailing pill indicators.
Item {
    id: root

    property bool isOpen: true
    property bool animateReveal: true
    property int activeTab: 0

    // Tab entries: { "icon": string, "title": string, "shape": MaterialShape.Shape }
    property var tabs: []
    property bool uniformTabWidths: true

    property int pillPadding: Math.round(4 * Theming.paddingMultiplier)
    property int tabHeight: Math.round(36 * Theming.paddingMultiplier)
    property int tabSpacing: Math.round(4 * Theming.spacingMultiplier)
    property int tabPaddingH: Math.round(14 * Theming.paddingMultiplier)

    property var tone: null
    property bool soundEnabled: true
    property bool showShape: true
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    property color trackColor: root.effTone ? root.effTone.bg : Theming.primaryContainer
    property color activeColor: root.effTone ? root.effTone.acc : Theming.primary
    property color activeContentColor: root.effTone ? root.effTone.accOn : Theming.primaryOn
    property color inactiveContentColor: root.effTone ? root.effTone.on : Theming.primaryContainerOn
    property color hoverColor: Theming.withAlpha(inactiveContentColor, Theming.opacityPress)

    property int _hoveredIndex: -1
    property int _layoutRev: 0
    readonly property real _hoverTargetIndex: root._hoveredIndex >= 0 ? root._hoveredIndex : root.activeTab
    readonly property real _uniformTabWidth: Math.max(1, (root.width - root.pillPadding * 2 - root.tabSpacing * Math.max(0, root.tabs.length - 1)) / Math.max(1, root.tabs.length))
    readonly property real _intrinsicImplicitWidth: {
        if (!root.uniformTabWidths)
            return tabsRow.implicitWidth + root.pillPadding * 2
        if (root._layoutRev < 0)
            return root.pillPadding * 2
        const count = tabsRepeater.count
        if (count <= 0)
            return root.pillPadding * 2
        let maxW = 0
        for (let i = 0; i < count; i++) {
            const item = tabsRepeater.itemAt(i)
            if (item)
                maxW = Math.max(maxW, item.implicitWidth)
        }
        return maxW * count + root.tabSpacing * Math.max(0, count - 1) + root.pillPadding * 2
    }

    property real _activeLead: root.activeTab
    property real _activeFollow: root.activeTab
    property real _hoverLead: root._hoverTargetIndex
    property real _hoverFollow: root._hoverTargetIndex

    signal tabSelected(int tab)

    function _tabRect(idx: real): var {
        if (root._layoutRev < 0)
            return ({
                    x: root.pillPadding,
                    w: 0
                })
        const count = tabsRepeater.count
        if (count <= 0)
            return ({
                    x: root.pillPadding,
                    w: 0
                })

        const clamped = Math.max(0, Math.min(count - 1, idx))
        const i0 = Math.floor(clamped)
        const i1 = Math.min(count - 1, Math.ceil(clamped))
        const t = clamped - i0
        const item0 = tabsRepeater.itemAt(i0)
        const item1 = tabsRepeater.itemAt(i1)
        if (!item0 || !item1)
            return ({
                    x: root.pillPadding,
                    w: 0
                })

        const x0 = root.pillPadding + item0.x
        const x1 = root.pillPadding + item1.x
        const r0 = x0 + item0.width
        const r1 = x1 + item1.width
        const x = x0 + (x1 - x0) * t
        const r = r0 + (r1 - r0) * t
        return ({
                x: x,
                w: Math.max(0, r - x)
            })
    }

    function _pillX(lead: real, follow: real): real {
        return _tabRect(Math.min(lead, follow)).x
    }

    function _pillWidth(lead: real, follow: real): real {
        const a = _tabRect(Math.min(lead, follow))
        const b = _tabRect(Math.max(lead, follow))
        return Math.max(0, (b.x + b.w) - a.x)
    }

    implicitWidth: root._intrinsicImplicitWidth
    implicitHeight: root.tabHeight + root.pillPadding * 2
    Component.onCompleted: Qt.callLater(() => root._layoutRev++)
    onVisibleChanged: if (visible)
        root._layoutRev++

    onActiveTabChanged: {
        _activeLead = root.activeTab
        _activeFollow = root.activeTab
    }

    on_HoverTargetIndexChanged: {
        _hoverLead = root._hoverTargetIndex
        _hoverFollow = root._hoverTargetIndex
    }

    transform: Translate {
        id: headerSlide
    }

    Behavior on _activeLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _activeFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _hoverLead {
        NumberAnimation {
            duration: MatusMotion.durationShort2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    Behavior on _hoverFollow {
        NumberAnimation {
            duration: MatusMotion.durationMedium2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveGlide
        }
    }

    RevealAnim {
        target: root.animateReveal ? root : null
        trigger: root.animateReveal && root.isOpen
        slide: root.animateReveal ? headerSlide : null
        vertical: true
        offset: root.animateReveal ? Math.round(18 * Theming.paddingMultiplier) : 0
        delayBase: 40
    }

    // Pill track background
    Rectangle {
        anchors.fill: parent
        radius: Theming.radiusPill
        color: root.trackColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Hover trailing pill
    Rectangle {
        id: hoverPill

        x: Math.round(root._pillX(root._hoverLead, root._hoverFollow))
        y: root.pillPadding
        width: Math.round(root._pillWidth(root._hoverLead, root._hoverFollow))
        height: root.tabHeight
        radius: height / 2
        color: root.hoverColor
        opacity: root._hoveredIndex >= 0 ? 1 : 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Active trailing pill
    Rectangle {
        id: activePill

        x: Math.round(root._pillX(root._activeLead, root._activeFollow))
        y: root.pillPadding
        width: Math.round(root._pillWidth(root._activeLead, root._activeFollow))
        height: root.tabHeight
        radius: height / 2
        color: root.activeColor

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    // Tabs row
    Row {
        id: tabsRow

        x: root.pillPadding
        y: root.pillPadding
        spacing: root.tabSpacing
        onWidthChanged: root._layoutRev++
        onChildrenRectChanged: root._layoutRev++

        Repeater {
            id: tabsRepeater

            model: root.tabs
            onItemAdded: root._layoutRev++
            onItemRemoved: root._layoutRev++

            Item {
                id: tabItem

                required property int index
                required property var modelData
                readonly property bool isActive: root.activeTab === tabItem.index

                implicitWidth: Math.round(contentRow.implicitWidth + root.tabPaddingH * 2)
                width: root.uniformTabWidths ? root._uniformTabWidth : implicitWidth
                height: root.tabHeight

                RowLayout {
                    id: contentRow

                    anchors.centerIn: parent
                    spacing: Math.round(6 * Theming.spacingMultiplier)

                    // Icon container with animated Material shape backdrop
                    Item {
                        implicitWidth: Math.round(24 * Theming.paddingMultiplier)
                        implicitHeight: Math.round(24 * Theming.paddingMultiplier)

                        MaterialShape {
                            anchors.centerIn: parent
                            visible: root.showShape
                            implicitSize: parent.width
                            shape: tabItem.modelData.shape
                            scale: tabItem.isActive ? 1.0 : 0.0
                            color: root.activeContentColor
                            opacity: tabItem.isActive ? Theming.opacityPress : 0.0

                            Behavior on scale {
                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }

                            Behavior on opacity {
                                MatusAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }
                        }

                        MatusIcon {
                            anchors.centerIn: parent
                            text: tabItem.modelData.icon
                            fill: tabItem.isActive ? 1.0 : 0.0
                            color: tabItem.isActive ? root.activeContentColor : root.inactiveContentColor
                            font.pixelSize: Theming.iconSizeSm

                            Behavior on color {
                                MatusColorAnim {
                                    type: MatusAnim.FastEffects
                                }
                            }

                            Behavior on fill {
                                MatusAnim {
                                    type: MatusAnim.FastSpatial
                                }
                            }
                        }
                    }

                    MatusText {
                        visible: text.length > 0
                        text: tabItem.modelData.title
                        color: tabItem.isActive ? root.activeContentColor : root.inactiveContentColor
                        size: Theming.fontSizeSmall
                        weight: tabItem.isActive ? MatusText.Weight.DemiBold : MatusText.Weight.Medium

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }

                MouseArea {
                    id: tabMa

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root._hoveredIndex = tabItem.index
                    onExited: {
                        if (root._hoveredIndex === tabItem.index)
                            root._hoveredIndex = -1
                    }
                    onClicked: {
                        if (root.soundEnabled)
                            MatusSoundService.playUi("ui-nav")
                        root.tabSelected(tabItem.index)
                    }
                }
            }
        }
    }
}

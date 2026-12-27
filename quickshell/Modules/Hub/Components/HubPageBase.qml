pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Hub

// Layout skeleton for Hub chapter pages: optional subpage title, optional pinned header, and scrollable body.
ColumnLayout {
    id: root

    required property string title
    property bool isSubPage: false
    // Embedded hosts (edit-mode panel) already title the page; hide the
    // opening section header that would repeat it
    property bool hideFirstSectionHeader: false
    property Item pinnedHeader: null
    property Item floatingAction: null
    readonly property alias flickable: bodyFlickable
    default property alias contentData: contentCol.data

    readonly property var hubWindow: QsWindow.window

    // Resolved from the window scope instead of push initial properties —
    // required properties on StackView-pushed components fail to apply.
    readonly property HubState hubState: hubWindow?.hubState ?? null
    property var tone: hubWindow?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool revealActive: _completed && root.visible && Boolean(hubWindow?.isOpen ?? hubWindow?.visible ?? false)
    property bool _completed: false
    property bool _destroyed: false
    property bool _edgesPending: false
    property bool _scrollPending: false
    // Use Map (pruned on children change / cleared on destruction) rather than WeakMap —
    // Qt 6 QV4 WeakMap has a GC bug with QObjectWrapper keys that returns dangling values.
    property var _edgeHooked: new Map()
    property var _scrollStates: new Map()
    readonly property real _restOffset: Math.round(20 * Theming.paddingMultiplier)
    readonly property real _topBuffer: Math.round(60 * Theming.paddingMultiplier)
    readonly property real _bottomBuffer: Math.round(100 * Theming.paddingMultiplier)

    // Derive connected-group first/last edges from visible runs
    function _updateEdges() {
        // Teardown-queued callLater runs after contentCol is destroyed
        if (root._destroyed)
            return
        const col = contentCol
        if (!col)
            return
        const kids = col.children
        let run = []
        const flush = () => {
            for (let i = 0; i < run.length; i++) {
                run[i].first = i === 0
                run[i].last = i === run.length - 1
            }
            run = []
        }
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if ((root.hideFirstSectionHeader || root.hubState === null) && c.objectName === "hubSectionHeader" && c.first === true && c.visible)
                c.visible = false
            if (c.connected !== undefined) {
                if (c.visible && c.connected !== false)
                    run.push(c)
                else if (c.visible)
                    flush()
            } else if (c.visible && c.height > 0) {
                flush()
            }
        }
        flush()
    }

    function _scheduleEdgesUpdate(): void {
        if (root._destroyed || root._edgesPending)
            return
        root._edgesPending = true
        Qt.callLater(() => {
            if (!root || root._destroyed)
                return
            root._edgesPending = false
            root._updateEdges()
        })
    }

    function _hookEdges() {
        if (root._destroyed)
            return
        const col = contentCol
        if (!col)
            return
        const kids = col.children
        const live = new Set()
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (!c)
                continue
            live.add(c)
            if (!root._edgeHooked.has(c)) {
                root._edgeHooked.set(c, true)
                c.visibleChanged.connect(root._scheduleEdgesUpdate)
                c.visibleChanged.connect(root._scheduleScrollReveal)
            }
        }
        root._edgeHooked.forEach((_, key) => {
            if (!live.has(key))
                root._edgeHooked.delete(key)
        })
        root._scrollStates.forEach((state, key) => {
            if (!live.has(key)) {
                if (state && state.anim)
                    root._detachScrollAnim(state)
                root._scrollStates.delete(key)
            }
        })
    }

    function _scheduleScrollReveal(): void {
        if (root._destroyed || !root._completed || root._scrollPending)
            return
        root._scrollPending = true
        Qt.callLater(() => {
            if (!root || root._destroyed)
                return
            root._scrollPending = false
            root._updateScrollReveal()
        })
    }

    function _detachScrollAnim(state: var): void {
        if (state.anim) {
            const animObj = state.anim
            state.anim = null
            if (typeof animObj.stopAndDetach === "function")
                animObj.stopAndDetach()
            if (typeof animObj.destroy === "function")
                animObj.destroy()
        }
    }

    function _stopAllScrollAnims(): void {
        root._scrollStates.forEach(state => {
            if (state && state.anim)
                root._detachScrollAnim(state)
        })
    }

    function _updateScrollReveal(): void {
        if (root._destroyed)
            return
        const col = contentCol
        if (!col || !bodyFlickable)
            return
        const active = root.revealActive && bodyFlickable.height > 0
        const minY = -root._topBuffer
        const maxY = bodyFlickable.height + root._bottomBuffer
        const offsetY = col.y - bodyFlickable.contentY
        const kids = col.children

        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (!c || (c.model !== undefined && c.delegate !== undefined))
                continue
            let state = root._scrollStates.get(c)
            if (!state) {
                state = {
                    inView: false,
                    anim: null
                }
                root._scrollStates.set(c, state)
            }

            if (!active || !c.visible || c.height <= 0) {
                if (state.inView) {
                    state.inView = false
                    root._detachScrollAnim(state)
                }
                continue
            }

            const relY = offsetY + c.y
            const inView = (relY + c.height) >= minY && relY <= maxY
            if (inView === state.inView)
                continue
            state.inView = inView
            if (inView) {
                root._detachScrollAnim(state)
                state.anim = scrollRevealAnimComp.createObject(c, {
                    targetItem: c,
                    restOffset: root._restOffset,
                    revealState: state
                })
            } else {
                root._detachScrollAnim(state)
            }
        }
    }

    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: Math.round(8 * Theming.spacingMultiplier)

    onHideFirstSectionHeaderChanged: root._scheduleEdgesUpdate()
    onRevealActiveChanged: root._scheduleScrollReveal()

    onPinnedHeaderChanged: {
        if (root.pinnedHeader && pinnedSlot) {
            root.pinnedHeader.parent = pinnedSlot
            root.pinnedHeader.anchors.fill = pinnedSlot
        }
    }
    onFloatingActionChanged: {
        if (root.floatingAction && floatingSlot) {
            root.floatingAction.parent = floatingSlot
            root.floatingAction.anchors.right = floatingSlot.right
            root.floatingAction.anchors.bottom = floatingSlot.bottom
        }
    }

    Component.onCompleted: {
        if (root.pinnedHeader && pinnedSlot) {
            root.pinnedHeader.parent = pinnedSlot
            root.pinnedHeader.anchors.fill = pinnedSlot
        }
        if (root.floatingAction && floatingSlot) {
            root.floatingAction.parent = floatingSlot
            root.floatingAction.anchors.right = floatingSlot.right
            root.floatingAction.anchors.bottom = floatingSlot.bottom
        }
        Qt.callLater(() => {
            if (!root || root._destroyed)
                return
            root._hookEdges()
            root._updateEdges()
            root._completed = true
            root._updateScrollReveal()
        })
    }

    Component.onDestruction: {
        root._destroyed = true
        root._stopAllScrollAnims()
        root._scrollStates.clear()
        root._edgeHooked.clear()
    }

    // Subpage title header (hidden in embedded hosts without hubState or compact drawer)
    MatusText {
        visible: root.isSubPage && root.hubState !== null && !(root.hubWindow?.compactRows ?? false)
        Layout.fillWidth: true
        Layout.leftMargin: Theming.spacingMd + contentCol._hPad
        Layout.rightMargin: Theming.spacingMd + contentCol._hPad
        text: root.title
        color: root.tone ? root.tone.on : Theming.surfaceOn
        size: Math.round(28 * Theming.fontMultiplier)
        weight: MatusText.Weight.DemiBold
    }

    // Scrollable body viewport
    Item {
        id: bodyBg

        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        // Optional pinned container at top of body
        Item {
            id: pinnedContainer

            visible: root.pinnedHeader !== null
            z: 10
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            implicitHeight: root.pinnedHeader ? (root.pinnedHeader.implicitHeight + Math.round(16 * Theming.paddingMultiplier)) : 0
            height: implicitHeight

            // Pinned background card
            Rectangle {
                id: pinnedBg

                anchors.fill: parent
                color: root.tone ? root.tone.bg : "transparent"

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.DefaultEffects
                    }
                }
            }

            // Pinned content slot with padding
            Item {
                id: pinnedSlot

                anchors.fill: parent
                anchors.topMargin: Math.round(8 * Theming.paddingMultiplier)
                anchors.bottomMargin: Math.round(8 * Theming.paddingMultiplier)
                anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
                anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
            }
        }

        // Optional floating action overlay anchored bottom-right above the scrollable body
        Item {
            id: floatingSlot

            visible: root.floatingAction !== null
            z: 30
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(24 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(24 * Theming.paddingMultiplier)
            implicitWidth: root.floatingAction ? root.floatingAction.implicitWidth : 0
            implicitHeight: root.floatingAction ? root.floatingAction.implicitHeight : 0
        }

        Item {
            id: bodyArea

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: pinnedContainer.visible ? pinnedContainer.bottom : parent.top
            anchors.topMargin: pinnedContainer.visible ? Theming.spacingSm : Theming.spacingMd
            anchors.leftMargin: (root.hubWindow?.compactRows ?? false) ? 0 : Theming.spacingMd
            anchors.rightMargin: (root.hubWindow?.compactRows ?? false) ? 0 : Theming.spacingMd
            anchors.bottomMargin: Theming.spacingMd

            // Scrollable content with top/bottom edge fading
            MatusFadeFlickable {
                id: bodyFlickable

                anchors.fill: parent
                contentWidth: width
                contentHeight: contentCol.implicitHeight + contentCol._topPad + contentCol._bottomPad
                boundsBehavior: Flickable.StopAtBounds
                onContentYChanged: root._updateScrollReveal()
                onHeightChanged: root._scheduleScrollReveal()

                // Focus-stealer: click on empty body area blurs active text inputs
                MouseArea {
                    x: contentCol.x
                    y: contentCol.y
                    width: contentCol.width
                    height: contentCol.implicitHeight
                    onClicked: bodyFlickable.forceActiveFocus()
                }

                ColumnLayout {
                    id: contentCol

                    readonly property real _hPad: Math.round(((root.hubWindow?.compactRows ?? false) ? 2 : 6) * Theming.paddingMultiplier)
                    readonly property real _topPad: Math.round(4 * Theming.paddingMultiplier)
                    readonly property real _bottomPad: Math.round(8 * Theming.paddingMultiplier)

                    x: _hPad
                    y: _topPad
                    width: Math.max(0, bodyFlickable.width - (_hPad * 2))
                    spacing: Math.round(2 * Theming.spacingMultiplier)
                    onChildrenChanged: {
                        root._hookEdges()
                        root._scheduleEdgesUpdate()
                        root._scheduleScrollReveal()
                    }
                }

                ScrollBar.vertical: MatusScrollBar {
                    thickness: Theming.spacingMd
                    flickable: bodyFlickable
                }
            }
        }
    }

    // Ephemeral scroll-reveal animator; detaches once settled
    Component {
        id: scrollRevealAnimComp

        QtObject {
            id: anim

            required property Item targetItem
            required property real restOffset
            property var revealState: null

            property var _baseTransforms: []
            property bool _detached: false

            readonly property Scale _scaleTx: Scale {
                origin.x: anim.targetItem ? anim.targetItem.width / 2 : 0
                origin.y: anim.targetItem ? anim.targetItem.height / 2 : 0
                xScale: 0.92
                yScale: 0.92
            }

            readonly property Translate _translateTx: Translate {
                y: anim.restOffset
            }

            readonly property ParallelAnimation _runner: ParallelAnimation {
                onFinished: {
                    if (!anim || anim._detached)
                        return
                    anim.stopAndDetach()
                    Qt.callLater(() => {
                        if (anim)
                            anim.destroy()
                    })
                }

                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                    target: anim._scaleTx
                    properties: "xScale,yScale"
                    from: 0.92
                    to: 1.0
                }

                MatusAnim {
                    type: MatusAnim.DefaultSpatial
                    target: anim._translateTx
                    property: "y"
                    from: anim.restOffset
                    to: 0.0
                }
            }

            function stopAndDetach(): void {
                if (anim._detached)
                    return
                anim._detached = true
                if (anim._runner.running)
                    anim._runner.stop()
                if (anim.targetItem)
                    anim.targetItem.transform = anim._baseTransforms
                if (anim.revealState && anim.revealState.anim === anim)
                    anim.revealState.anim = null
                anim.revealState = null
            }

            Component.onCompleted: {
                if (!anim.targetItem)
                    return
                const list = []
                for (let i = 0; i < anim.targetItem.transform.length; i++)
                    list.push(anim.targetItem.transform[i])
                anim._baseTransforms = list.slice()
                list.push(anim._scaleTx)
                list.push(anim._translateTx)
                anim.targetItem.transform = list
                anim._runner.start()
            }
        }
    }
}

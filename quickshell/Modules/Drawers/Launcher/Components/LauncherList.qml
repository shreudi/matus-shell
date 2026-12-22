pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Components.Visual

// Scrollable results list capped to maxVisibleItems rows.
Item {
    id: root

    property var model
    property Component delegate
    property int maxVisibleItems: 8
    property int rowHeight: Theming.launcherRowHeight

    property alias currentIndex: listViewRef.currentIndex
    property alias count: listViewRef.count
    property alias contentY: listViewRef.contentY
    property alias contentHeight: listViewRef.contentHeight
    property alias listView: listViewRef

    readonly property bool _simple: MatusConfig.launcher.style === "simple"

    function incrementCurrentIndex() {
        if (listViewRef.count > 0) {
            listViewRef.incrementCurrentIndex()
            listViewRef.positionViewAtIndex(listViewRef.currentIndex, ListView.Contain)
        }
    }

    function decrementCurrentIndex() {
        if (listViewRef.count > 0) {
            listViewRef.decrementCurrentIndex()
            listViewRef.positionViewAtIndex(listViewRef.currentIndex, ListView.Contain)
        }
    }

    function positionViewAtIndex(index, mode) {
        listViewRef.positionViewAtIndex(index, mode)
    }

    height: listViewRef.count > 0 ? Math.min(maxVisibleItems * rowHeight + Math.max(0, maxVisibleItems - 1) * listViewRef.spacing, listViewRef.contentHeight) : 0
    visible: height > 0

    ListView {
        id: listViewRef

        anchors.fill: parent
        model: root.model
        delegate: root.delegate
        currentIndex: -1
        clip: true
        reuseItems: true
        cacheBuffer: Math.max(320, root.rowHeight * 4)
        spacing: root._simple ? 0 : Theming.spacingXs
        highlightMoveDuration: MatusMotion.durationShort2
        highlightMoveVelocity: -1
        layer.enabled: listViewRef.visible && listViewRef.height > 0 && listViewRef.contentHeight > listViewRef.height
        layer.effect: MatusFadeEffect {
            view: listViewRef
            fadeLeft: false
            fadeRight: false
        }

        ScrollBar.vertical: MatusScrollBar {
            flickable: listViewRef
        }

        MatusTrackpadWheel {
            flickable: listViewRef
        }
    }
}

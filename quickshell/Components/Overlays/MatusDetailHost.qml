import QtQuick
import qs.Components.Animations

// Warm detail viewport that animates height and caches loaded content across opens
Item {
    id: root

    property bool expanded: false
    // Fixed height, or -1 to track the loaded item's implicitHeight
    property real detailHeight: 300
    property bool holderOpen: true
    // Prefer source: over sourceComponent: to avoid Repeater delegate scoping issues
    property url source: ""
    property Component sourceComponent: null
    readonly property alias item: detailLoader.item
    readonly property real effectiveDetailHeight: detailHeight >= 0 ? detailHeight : (detailLoader.item ? detailLoader.item.implicitHeight : 0)

    property bool _warm: false
    property bool _expanding: false

    function flush() {
        flushTimer.stop()
        _warm = false
    }

    width: parent ? parent.width : 0
    height: expanded ? effectiveDetailHeight : 0
    clip: true
    visible: expanded || height > 0.5

    onExpandedChanged: {
        _expanding = expanded
        if (expanded) {
            _warm = true
            // Re-run open-time visuals on every warm expand
            if (detailLoader.item && typeof detailLoader.item.detailExpanded === "function")
                detailLoader.item.detailExpanded()
        }
    }

    onHolderOpenChanged: {
        if (holderOpen) {
            flushTimer.stop()
            // Re-warm details still expanded across the close
            if (expanded)
                _warm = true
        } else if (_warm) {
            flushTimer.start()
        }
    }

    Loader {
        id: detailLoader

        active: root._warm
        width: parent.width
        height: root.effectiveDetailHeight
        source: root.source
        sourceComponent: root.sourceComponent
    }

    // Avoid overshoot on collapse by swapping to SlowEffects
    Behavior on height {
        MatusAnim {
            type: root._expanding ? MatusAnim.FastSpatial : MatusAnim.SlowEffects
        }
    }

    // Free cached content after 5 min of inactivity
    Timer {
        id: flushTimer

        interval: 300000
        onTriggered: {
            if (!root.holderOpen && !root.expanded)
                root._warm = false
        }
    }
}

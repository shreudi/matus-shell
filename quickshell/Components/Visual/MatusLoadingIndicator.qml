import QtQuick
import qs.Core
import qs.Components.Animations

// Material linear indeterminate disjoint progress bar
Item {
    id: root

    property bool running: false
    property color trackColor: Theming.secondaryContainer
    property color indicatorColor: Theming.primary
    property real barHeight: Theming.spacingSm
    property real _progress: 0
    readonly property real _seg1Left: root._edge(1267, 533, 0.2, 0.0, 0.8, 1.0)
    readonly property real _seg1Right: root._edge(1000, 567, 0.4, 0.0, 1.0, 1.0)
    readonly property real _seg2Left: root._edge(333, 850, 0.0, 0.0, 0.65, 1.0)
    readonly property real _seg2Right: root._edge(0, 750, 0.1, 0.0, 0.45, 1.0)

    // UnitBezier eval mapping x->y for control points (x1,y1), (x2,y2)
    function _bezier(x1, y1, x2, y2, t) {
        const cx = 3 * x1
        const bx = 3 * (x2 - x1) - cx
        const ax = 1 - cx - bx
        const cy = 3 * y1
        const by = 3 * (y2 - y1) - cy
        const ay = 1 - cy - by
        let s = t
        for (let i = 0; i < 8; ++i) {
            const cur = ((ax * s + bx) * s + cx) * s - t
            if (Math.abs(cur) < 1e-6)
                break
            const der = (3 * ax * s + 2 * bx) * s + cx
            if (Math.abs(der) < 1e-6)
                break
            s -= cur / der
        }
        return ((ay * s + by) * s + cy) * s
    }

    // Per-edge fraction within one 1800ms cycle (MDC constants)
    function _edge(delay, duration, x1, y1, x2, y2) {
        const elapsed = root._progress * 1800
        const local = (elapsed - delay) / duration
        if (local <= 0)
            return 0

        if (local >= 1)
            return 1

        return root._bezier(x1, y1, x2, y2, local)
    }

    implicitHeight: barHeight
    implicitWidth: 200

    // Master 0→1 progress driving the disjoint segment edges.
    NumberAnimation on _progress {
        running: root.running && root.visible
        from: 0
        to: 1
        duration: 1800
        loops: Animation.Infinite
        easing.type: Easing.Linear
    }

    Item {
        id: content

        anchors.fill: parent
        opacity: root.running ? 1 : 0

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.DefaultEffects
            }
        }

        Rectangle {
            id: track

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: root.barHeight
            radius: height / 2
            color: root.trackColor
        }

        Rectangle {
            height: root.barHeight
            radius: height / 2
            color: root.indicatorColor
            visible: root._seg1Right > root._seg1Left
            x: root._seg1Left * track.width
            width: (root._seg1Right - root._seg1Left) * track.width
        }

        Rectangle {
            height: root.barHeight
            radius: height / 2
            color: root.indicatorColor
            visible: root._seg2Right > root._seg2Left
            x: root._seg2Left * track.width
            width: (root._seg2Right - root._seg2Left) * track.width
        }
    }
}

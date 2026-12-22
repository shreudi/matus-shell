pragma ComponentBehavior: Bound

import QtQuick
import qs.Components.Animations

// Smoothly scales vertical trackpad pixelDelta while leaving discrete mouse wheels native.
WheelHandler {
    id: root

    required property Flickable flickable

    property real multiplier: 3.2

    property real _scrollTargetY: 0
    property bool _scrollTargetActive: false
    readonly property MatusAnim _scrollAnim: MatusAnim {
        target: root.flickable
        property: "contentY"
        type: MatusAnim.FastEffects
        onFinished: root._scrollTargetActive = false
    }
    readonly property Connections _flickConnections: Connections {
        function onDragStarted() {
            root._scrollAnim.stop()
            root._scrollTargetActive = false
        }

        function onFlickStarted() {
            root._scrollAnim.stop()
            root._scrollTargetActive = false
        }

        target: root.flickable
    }

    enabled: root.flickable.interactive
    acceptedDevices: PointerDevice.TouchPad
    blocking: false
    onWheel: event => {
        // Discrete mouse wheels send multiples of 120 with no scroll phase — let Qt handle them natively
        const isDiscreteWheel = event.phase === Qt.NoScrollPhase && event.angleDelta.y !== 0 && (Math.abs(event.angleDelta.y) % 120 === 0)
        if (event.pixelDelta.y === 0 || isDiscreteWheel) {
            root._scrollAnim.stop()
            root._scrollTargetActive = false
            return
        }

        const minY = root.flickable.originY
        const maxY = Math.max(minY, minY + root.flickable.contentHeight - root.flickable.height)
        if (maxY <= minY)
            return
        if (root.flickable.flicking)
            root.flickable.cancelFlick()

        const baseY = (!root._scrollTargetActive || event.phase === Qt.ScrollBegin) ? root.flickable.contentY : root._scrollTargetY
        const targetY = Math.max(minY, Math.min(baseY - event.pixelDelta.y * root.multiplier, maxY))
        root._scrollTargetY = targetY
        root._scrollTargetActive = true

        root._scrollAnim.stop()
        root._scrollAnim.from = root.flickable.contentY
        root._scrollAnim.to = targetY
        root._scrollAnim.start()

        event.accepted = true
    }
}

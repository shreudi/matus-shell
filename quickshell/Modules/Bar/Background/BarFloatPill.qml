pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import qs.Core

Item {
    id: root

    property bool active: false
    property var bar: null

    readonly property var shape: {
        if (!root.active || !root.bar || !root.bar.geometry || !root.bar.state)
            return null
        const geometry = root.bar.geometry
        const rect = geometry.barRect
        const offset = root.bar.state.offsetDelta
        const radius = MatusConfig.bar.floatRadius
        let x = rect.x + offset.x
        let y = rect.y + offset.y
        let w = rect.width
        let h = rect.height
        // Bleed square boundary edges 2px offscreen to prevent fwidth AA seam.
        if (radius <= 0) {
            const bleed = 2
            if (x <= 0 && x + w > 0) {
                x -= bleed
                w += bleed
            }
            if (x + w >= geometry.windowWidth && x < geometry.windowWidth)
                w += bleed
            if (y <= 0 && y + h > 0) {
                y -= bleed
                h += bleed
            }
            if (y + h >= geometry.windowHeight && y < geometry.windowHeight)
                h += bleed
        }
        return BlobFieldShapes.bodyShape("barMiddle", Qt.rect(x, y, w, h), {
            tl: radius,
            tr: radius,
            br: radius,
            bl: radius
        }, {
            material: 1
        })
    }
}

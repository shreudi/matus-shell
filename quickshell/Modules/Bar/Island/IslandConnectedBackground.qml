pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Modules.Bar

Item {
    id: root

    property var bar: null
    property bool frameActive: false

    readonly property var dynamicIsland: bar ? bar.dynamicIsland : null
    // Bar edge as geometry Orientation/Edge; MatusConfig fallback covers the null-bar startup edge.
    readonly property int barOrientation: bar && bar.geometry ? bar.geometry.orientation : ((MatusConfig.bar.position === "left" || MatusConfig.bar.position === "right") ? BarGeometry.Orientation.Vertical : BarGeometry.Orientation.Horizontal)
    readonly property int barEdge: bar && bar.geometry ? bar.geometry.edge : ((MatusConfig.bar.position === "bottom" || MatusConfig.bar.position === "right") ? BarGeometry.Edge.End : BarGeometry.Edge.Start)
    readonly property bool islandAtTop: root.barOrientation === BarGeometry.Orientation.Vertical || root.barEdge === BarGeometry.Edge.Start
    readonly property bool active: bar && dynamicIsland && bar.geometry.isDynamicIslandNotch
    readonly property real effectiveRadius: dynamicIsland ? dynamicIsland.effectiveRadius : _cornerSize
    readonly property real revealProgress: bar ? bar.state.dynamicIslandSilhouetteProgress : 1
    readonly property var islandOffset: bar && bar.dynamicIslandHitbox ? bar.dynamicIslandHitbox.offsetDelta : Qt.rect(0, 0, 0, 0)
    // Jelly across extent in px (notch always grows vertically from its screen edge).
    readonly property real _across: {
        const rect = root.active && root.bar ? root.bar.dynamicIslandHitbox.hitboxRect : null
        return rect && rect.height > 0 ? BlobJelly.jellyExtent(rect.height, root._cornerSize, root.revealProgress) : 0
    }
    readonly property real _cornerFlatten: BlobJelly.cornerFlatten(root.revealProgress)
    readonly property real _cornerSize: MatusConfig.bar.island.roundCornerSize
    // Connected-island deform matrix wired to DynamicIsland via shell backgrounds.
    readonly property var deformMatrix: {
        if (!root.active || MatusConfig.bar.mode !== "connected" || !root.dynamicIsland)
            return Qt.matrix4x4()
        const island = root.dynamicIsland
        const width = island.width > 0 ? island.width : island.currentWidth
        const height = island.height > 0 ? island.height : island.currentHeight
        return notchJelly.matrixFor(width, height, true, root.islandAtTop)
    }

    // Use the island hitbox as screen-space source (vertical bars stay top-centered).
    readonly property var fieldFeed: ({
            shapes: (() => {
                    if (!root.active || !root.bar || MatusConfig.bar.mode !== "connected" || root._across <= 0)
                        return []
                    const g = root.bar.geometry
                    const rect = root.bar.dynamicIslandHitbox.hitboxRect
                    const islandCorners = BlobFieldShapes.edgeCorners(BlobFieldShapes.Horizontal, root.islandAtTop, root.effectiveRadius * root._cornerFlatten)
                    const islandY = (root.islandAtTop ? 0 : g.windowHeight - root._across) + root.islandOffset.y
                    const body = notchJelly.rectFor(Qt.rect(rect.x + root.islandOffset.x, islandY, rect.width, root._across), true, root.islandAtTop)
                    const shapes = [BlobFieldShapes.bodyShape("island", body, islandCorners, {
                            joins: root.frameActive ? "frame" : "islandEdge",
                            fuse: root._cornerSize,
                            material: 0
                        })]
                    if (!root.frameActive) {
                        const k = root._cornerSize
                        shapes.push(BlobFieldShapes.edgeShape("islandEdge", Qt.rect(-k, root.islandAtTop ? -k : g.windowHeight, g.windowWidth + 2 * k, k)))
                    }
                    return shapes
                })(),
            dent: notchJelly.dent,
            deforms: ({
                    island: deformMatrix
                })
        })

    anchors.fill: parent
    visible: root.active

    MatusJellySurface {
        id: notchJelly

        source: root._across
        separateDentSpring: true
        dentEnabled: root.frameActive && root.bar && !root.bar.state.dynamicIslandReveal && root.bar.state.dynamicIslandSilhouetteProgress <= BlobJelly.closeSlapGate
        dentX: {
            const rect = root.bar && root.bar.dynamicIslandHitbox ? root.bar.dynamicIslandHitbox.hitboxRect : null
            return rect ? rect.x + root.islandOffset.x + rect.width / 2 : 0
        }
        dentY: root.islandAtTop ? 0 : (root.bar && root.bar.geometry ? root.bar.geometry.windowHeight : 0)
        dentReach: root._cornerSize * 3
    }
}

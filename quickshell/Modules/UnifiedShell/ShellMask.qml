pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Region {
    id: root

    required property var barContent
    required property var drawersContent

    // Bar widgets
    Region {
        item: root.barContent ? root.barContent.contentMaskItem : null
    }

    // Edge hover zones
    Region {
        item: root.barContent ? root.barContent.hoverZones.topMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.hoverZones.bottomMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.hoverZones.dynamicIslandBridgeMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.hoverZones.dynamicIslandEdgeMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.hoverZones.dashboardTopMaskItem : null
    }

    // Isolated section islands
    Region {
        item: root.barContent ? root.barContent.sectionHitboxes.leftMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.sectionHitboxes.middleMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.sectionHitboxes.rightMaskItem : null
    }

    // Dynamic island
    Region {
        item: root.barContent ? root.barContent.dynamicIslandHitbox.hitboxMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.dynamicIslandHitbox.leftBubblesMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.dynamicIslandHitbox.rightBubblesMaskItem : null
    }
    Region {
        item: root.barContent ? root.barContent.dynamicIslandHitbox.outsideCatcherMaskItem : null
    }

    // Drawers
    Region {
        item: root.drawersContent ? root.drawersContent.launcherMaskItem : null
    }
    Region {
        item: root.drawersContent ? root.drawersContent.dockEdgeMaskItem : null
    }
    Region {
        item: root.drawersContent ? root.drawersContent.dockContentMaskItem : null
    }
    Region {
        item: root.drawersContent ? root.drawersContent.dockBufferMaskItem : null
    }
    Region {
        item: root.drawersContent ? root.drawersContent.dockPreviewMaskItem : null
    }
}

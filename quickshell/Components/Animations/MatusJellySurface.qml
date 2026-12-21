pragma ComponentBehavior: Bound

import "./BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core

// Blob spring and optional dent spring for one closing surface.
Item {
    id: root

    // Extent in px or BlobJelly.closeDrive.
    property real source: 0
    // Freeze stretch at 1 while close-drive rests; dent stretch stays live.
    property bool driveGated: false
    property bool blobSlap: false
    property real blobGain: 0.006
    property real blobMaxStretch: 0.35
    property real blobStiffness: 200
    property real blobDamping: 16
    property bool dentEnabled: false
    property real dentGain: BlobJelly.slapGain
    property real dentMaxStretch: BlobJelly.slapMaxStretch
    // Hotter dent tuning with its own spring (implies separateDentSpring).
    property bool dentSlap: false
    property bool separateDentSpring: false
    // Junction slapped by the dent, in background field coordinates.
    property real dentX: 0
    property real dentY: 0
    property real dentReach: 0
    property real dentThickness: MatusConfig.bar.connectedFrameThickness

    readonly property real stretch: root.driveGated && root.source === 0 ? 1 : blobSpring.stretch
    readonly property bool _dentSpringLive: root.separateDentSpring || root.dentSlap
    readonly property real dentStretch: root._dentSpringLive ? dentSpring.stretch : blobSpring.stretch
    readonly property bool active: root._dentSpringLive ? dentSpring.active : blobSpring.active
    readonly property var dent: root.dentEnabled && root.dentReach > 0 ? BlobJelly.dent(root.dentX, root.dentY, root.dentReach, root.dentThickness, root.dentStretch) : null

    function matrixFor(width, height, motionVertical, atStart, compressPerpendicular, intensity) {
        return blobSpring.matrixFor(width, height, motionVertical, atStart, compressPerpendicular, intensity)
    }

    function rectFor(rect, motionVertical, atStart, compress, stretchOverride) {
        return blobSpring.rectFor(rect, motionVertical, atStart, compress, stretchOverride)
    }

    MatusJelly {
        id: blobSpring

        source: root.source
        gain: root.blobSlap ? BlobJelly.slapGain : root.blobGain
        maxStretch: root.blobSlap ? BlobJelly.slapMaxStretch : root.blobMaxStretch
        stiffness: root.blobStiffness
        damping: root.blobDamping
    }

    MatusJelly {
        id: dentSpring

        // Always connected so the dent can be ready when its output gate opens.
        source: root._dentSpringLive ? root.source : 0
        gain: root.dentSlap ? BlobJelly.deepSlapGain : root.dentGain
        maxStretch: root.dentSlap ? BlobJelly.deepSlapMaxStretch : root.dentMaxStretch
    }
}

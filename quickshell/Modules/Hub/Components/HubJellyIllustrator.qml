pragma ComponentBehavior: Bound

import "../../../Components/Animations/BlobJelly.js" as BlobJelly
import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Modules.Hub
import qs.Modules.UnifiedShell

MatusConnectedRect {
    id: root

    property var tone: null
    property bool pageShown: true
    property real _demoProgress: 0
    property bool _demoOpen: false

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool _isPageShown: pageShown && root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)
    readonly property real _illustratorRadius: Theming.radiusLg
    readonly property real _edgeRadius: MatusConfig.dock.roundCornerRadius
    readonly property real _bandThickness: Math.round(10 * Theming.paddingMultiplier)
    readonly property real _extent: Math.max(root._illustratorRadius + root._edgeRadius, stage.height * 0.72)
    readonly property real _across: root._demoProgress > 0 ? BlobJelly.jellyExtent(root._extent, root._edgeRadius, root._demoProgress) : 0
    readonly property real _blobStretch: closeSurface.stretch !== 1 ? closeSurface.stretch : (root._demoOpen ? revealJelly.stretch : 1)
    readonly property var _previewShapes: {
        if (root._across <= 0 || stage.width <= 0 || stage.height <= 0)
            return []
        const fuseScale = BlobJelly.fuseScale(root._across, root._edgeRadius)
        const width = stage.width * 0.72
        const rect = Qt.rect((stage.width - width) / 2, stage.height - root._across, width, root._across)
        const body = closeSurface.rectFor(rect, true, false, true, root._blobStretch)
        return [BlobFieldShapes.bodyShape("drawer", body, BlobFieldShapes.edgeCorners(BlobFieldShapes.Horizontal, false, root._illustratorRadius), {
                joins: "frame",
                fuse: root._edgeRadius * fuseScale,
                material: 1
            })]
    }

    implicitWidth: parent ? parent.width : 0
    implicitHeight: Math.round(156 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    // Reuse the drawer's open spring and close-slap sources for this miniature.
    SequentialAnimation {
        running: root.enabled && root._isPageShown
        loops: Animation.Infinite

        ScriptAction {
            script: root._demoOpen = true
        }

        MatusAnim {
            target: root
            property: "_demoProgress"
            to: 1
            type: MatusAnim.DefaultSpatial
        }

        PauseAnimation {
            duration: MatusMotion.durationDefaultSpatial
        }

        ScriptAction {
            script: root._demoOpen = false
        }

        MatusAnim {
            target: root
            property: "_demoProgress"
            to: 0
            type: MatusAnim.DefaultSpatial
        }

        PauseAnimation {
            duration: MatusMotion.durationSlowSpatial
        }
    }

    MatusJellySurface {
        id: closeSurface

        source: BlobJelly.closeDrive(root._demoOpen, root._demoProgress)
        driveGated: true
        dentEnabled: !root._demoOpen && root._across <= 0
        dentX: stage.width / 2
        dentY: stage.height
        dentReach: stage.width * 0.36
        dentThickness: root._bandThickness
        dentSlap: true
    }

    MatusNotchJelly {
        id: revealJelly

        source: root._demoOpen && root._demoProgress < 1 ? root._across : 0
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)
        spacing: Math.round(10 * Theming.spacingMultiplier)

        Item {
            id: stage

            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                radius: Math.round(12 * Theming.radiusMultiplier)
                color: Theming.withAlpha(root.effTone.frame, Theming.opacityHint)
            }

            BlobField {
                anchors.fill: parent
                tint: root.effTone.acc
                floatTint: root.effTone.acc
                smoothing: Math.round(12 * Theming.paddingMultiplier)
                framed: true
                frameTop: 0
                frameLeft: 0
                frameRight: 0
                frameBottom: root._bandThickness
                dents: closeSurface.dent ? [closeSurface.dent] : []
                shapes: root._previewShapes
            }
        }
    }
}

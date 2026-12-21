pragma ComponentBehavior: Bound

import "../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import "../../Components/Animations/BlobJelly.js" as BlobJelly
import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

    property var drawers: null
    property bool frameActive: false
    property real panelRevealProgress: drawers ? drawers.revealProgress : 0

    readonly property var contentDeformMatrix: _deformSurface ? _deformSurface.matrixFor(root._panelWidth, root._panelHeight, true, root._dockAtTop) : Qt.matrix4x4()
    readonly property var fieldFeed: ({
            shapes: (() => {
                    if (root._across <= 0)
                        return []
                    const r = root._roundedCornerRadius
                    const across = root._across
                    const fuseScale = BlobJelly.fuseScale(across, r)
                    const width = root._panelWidth + 2
                    const bodyX = (root.width - width) / 2 + (root.drawers.orientationOffsetX || 0)
                    const bodyY = root._dockAtTop ? root._frameInset : (root.height - across - root._frameInset)
                    const body = closeSurface.rectFor(Qt.rect(bodyX, bodyY, width, across), true, root._dockAtTop, true, root._blobStretch)
                    const shapes = [BlobFieldShapes.bodyShape("drawer", body, BlobFieldShapes.edgeCorners(BlobFieldShapes.Horizontal, root._dockAtTop, root._drawerRadius), {
                            joins: root.frameActive ? "frame" : "drawerEdge",
                            fuse: r * fuseScale
                        })]
                    if (!root.frameActive) {
                        const edgeGuard = 2
                        shapes.push(BlobFieldShapes.edgeShape("drawerEdge", Qt.rect(-r, root._dockAtTop ? -r - edgeGuard : root.height + edgeGuard, root.width + 2 * r, r)))
                    }
                    return shapes
                })(),
            dent: closeSurface.dent,
            deforms: ({
                    drawer: contentDeformMatrix
                })
        })

    readonly property bool _isBottom: drawers ? drawers.isBottom : (MatusConfig.bar.position === "bottom")
    readonly property bool _dockAtTop: _isBottom
    readonly property int _frameInset: drawers ? drawers.frameInset : 0
    readonly property real _roundedCornerRadius: drawers ? drawers.roundedCornerRadius : MatusConfig.dock.roundCornerRadius
    readonly property real _drawerRadius: Theming.radiusLg
    readonly property real _floatRadius: MatusConfig.dock.floatRadius
    readonly property bool _isFloat: MatusConfig.dock.mode === "float"
    readonly property bool _isSlide: drawers ? drawers.isSlide : false
    readonly property real _panelShapeHeight: Math.max(_drawerRadius + _roundedCornerRadius, _panelHeight)
    property real _panelWidth: drawers ? drawers.panelWidth : 0
    property real _panelHeight: drawers ? drawers.panelHeight : 0
    property real _lastOpenWidth: 0
    property real _revealJellyHeight: 0
    readonly property var _revealSurface: root.drawers && root.drawers.reveal && root.drawers.revealAnimating ? drawerRevealJelly : null
    readonly property var _deformSurface: closeSurface.stretch !== 1 ? closeSurface : _revealSurface
    readonly property real _blobStretch: _deformSurface ? _deformSurface.stretch : 1
    readonly property real _across: (!root._isFloat && root.drawers && root._panelWidth > 0 && root.panelRevealProgress > 0) ? BlobJelly.jellyExtent(root._panelShapeHeight, root._roundedCornerRadius, root.panelRevealProgress) : 0
    // Latched-height twin of _across so reveal wobble doesn't fire on reflows.
    readonly property real _revealAcross: (!root._isFloat && root.drawers && root._revealJellyHeight > 0 && root.panelRevealProgress > 0 && root.drawers.reveal && root.drawers.revealAnimating) ? BlobJelly.jellyExtent(Math.max(root._drawerRadius + root._roundedCornerRadius, root._revealJellyHeight), root._roundedCornerRadius, root.panelRevealProgress) : 0

    function _trackOpenWidth() {
        if (root.panelRevealProgress > 0)
            root._lastOpenWidth = Math.max(root._lastOpenWidth, root._panelWidth)
    }

    // Hold dent reach until the spring finishes wobbling.
    function _clearOpenWidthIfSettled() {
        if (root.panelRevealProgress <= 0 && Math.abs(closeSurface.dentStretch - 1) < 0.001)
            root._lastOpenWidth = 0
    }

    on_PanelWidthChanged: root._trackOpenWidth()

    onPanelRevealProgressChanged: {
        root._trackOpenWidth()
        if (root.panelRevealProgress > 0 && root._revealJellyHeight <= 0 && root.drawers)
            root._revealJellyHeight = root.drawers.panelHeight
        if (root.panelRevealProgress <= 0) {
            root._revealJellyHeight = 0
            root._clearOpenWidthIfSettled()
        }
    }

    anchors.fill: parent

    Behavior on _panelWidth {
        enabled: !root._isSlide || root.panelRevealProgress >= 1

        MatusAnim {
            type: MatusAnim.SlowEffects
        }
    }

    Behavior on _panelHeight {
        enabled: !root._isSlide || root.panelRevealProgress >= 1

        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    MatusJellySurface {
        id: closeSurface

        source: root.drawers ? BlobJelly.closeDrive(root.drawers.reveal, root.panelRevealProgress) : 0
        driveGated: true
        dentEnabled: root.frameActive && root.drawers && !root._isFloat && !root.drawers.reveal && root._across <= 0
        dentX: root.width / 2 + (root.drawers ? (root.drawers.orientationOffsetX || 0) : 0)
        dentY: root._dockAtTop ? 0 : root.height
        dentReach: Math.max(root._panelWidth, root._lastOpenWidth) / 2
        dentSlap: true
    }

    MatusJellySurface {
        id: drawerRevealJelly

        source: root._revealAcross
    }

    Connections {
        function onDentStretchChanged() {
            root._clearOpenWidthIfSettled()
        }

        target: closeSurface
    }

    Item {
        id: drawerVisuals

        readonly property real _pillWidth: root._panelWidth + 2

        width: _pillWidth + 2 * root._roundedCornerRadius
        height: root._panelShapeHeight
        y: !root._dockAtTop ? (parent.height - height - root._frameInset) : root._frameInset
        anchors.horizontalCenter: parent.horizontalCenter

        transform: Translate {
            x: root.drawers ? root.drawers.orientationOffsetX : 0
            y: root._isFloat ? ((root._dockAtTop ? -1 : 1) * (1 - root.panelRevealProgress) * (root._panelHeight + root._frameInset + Math.round(10 * Theming.paddingMultiplier))) : 0
        }

        Item {
            id: drawerShapes

            width: parent.width
            height: root._panelShapeHeight
            y: !root._dockAtTop ? (parent.height - height) : 0

            // Float mode capsule
            Rectangle {
                visible: root._isFloat
                y: !root._dockAtTop ? (parent.height - height) : 0
                anchors.horizontalCenter: parent.horizontalCenter
                width: root._panelWidth
                height: root._panelHeight
                radius: root._floatRadius
                color: Theming.surface

                MatusShellShadow {
                    active: root.panelRevealProgress > 0.001
                }
            }
        }
    }
}

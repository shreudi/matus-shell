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

    readonly property var contentDeformMatrix: {
        if (_deformSurface)
            return _deformSurface.matrixFor(root._panelWidth, root._panelHeight, !root._isVertical, root._dockAtStart)
        return root._resizeMatrix
    }
    readonly property var fieldFeed: ({
            shapes: (() => {
                    if (root._across <= 0)
                        return []
                    const r = root._roundedCornerRadius
                    const across = root._across
                    const fuseScale = BlobJelly.fuseScale(across, r)
                    if (root._isVertical) {
                        const h = root._panelHeight + 2
                        const bodyX = root._dockAtStart ? root._frameInset : (root.width - across - root._frameInset)
                        const bodyY = (root.height - h) / 2
                        let body = closeSurface.rectFor(Qt.rect(bodyX, bodyY, across, h), false, root._dockAtStart, true, root._blobStretch)
                        if (!_deformSurface && root._resizeAlongStretch !== 1) {
                            const nh = body.height * root._resizeAlongStretch
                            body = Qt.rect(body.x, body.y + (body.height - nh) / 2, body.width, nh)
                        }
                        const shapes = [BlobFieldShapes.bodyShape("drawer", body, BlobFieldShapes.edgeCorners(BlobFieldShapes.Vertical, root._dockAtStart, root._drawerRadius), {
                                joins: root.frameActive ? "frame" : "drawerEdge",
                                fuse: r * fuseScale
                            })]
                        if (!root.frameActive) {
                            const edgeGuard = 2
                            shapes.push(BlobFieldShapes.edgeShape("drawerEdge", Qt.rect(root._dockAtStart ? -r - edgeGuard : root.width + edgeGuard, -r, r, root.height + 2 * r)))
                        }
                        return shapes
                    }
                    const width = root._panelWidth + 2
                    const bodyX = (root.width - width) / 2 + (root.drawers.orientationOffsetX || 0)
                    const bodyY = root._dockAtTop ? root._frameInset : (root.height - across - root._frameInset)
                    let body = closeSurface.rectFor(Qt.rect(bodyX, bodyY, width, across), true, root._dockAtTop, true, root._blobStretch)
                    if (!_deformSurface && root._resizeAlongStretch !== 1) {
                        const nw = body.width * root._resizeAlongStretch
                        body = Qt.rect(body.x + (body.width - nw) / 2, body.y, nw, body.height)
                    }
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

    readonly property string _dockPosition: drawers ? drawers.dockPosition : MatusConfig.effectiveDockPosition()
    readonly property bool _isVertical: _dockPosition === "left" || _dockPosition === "right"
    readonly property bool _dockAtStart: _dockPosition === "top" || _dockPosition === "left"
    readonly property bool _dockAtTop: _dockPosition === "top"
    readonly property int _frameInset: drawers ? drawers.frameInset : 0
    readonly property real _roundedCornerRadius: drawers ? drawers.roundedCornerRadius : MatusConfig.dock.roundCornerRadius
    readonly property real _drawerRadius: Theming.radiusLg
    readonly property real _floatRadius: MatusConfig.dock.floatRadius
    readonly property bool _isFloat: MatusConfig.dock.mode === "float"
    readonly property bool _isSlide: drawers ? drawers.isSlide : false
    readonly property real _panelShapeExtent: Math.max(_drawerRadius + _roundedCornerRadius, root._isVertical ? _panelWidth : _panelHeight)
    readonly property real _panelShapeHeight: Math.max(_drawerRadius + _roundedCornerRadius, _panelHeight)
    property real _panelWidth: drawers ? drawers.panelWidth : 0
    property real _panelHeight: drawers ? drawers.panelHeight : 0
    property real _lastOpenWidth: 0
    property real _revealJellyHeight: 0
    readonly property var _revealSurface: root.drawers && root.drawers.reveal && root.drawers.revealAnimating ? drawerRevealJelly : null
    readonly property var _deformSurface: closeSurface.stretch !== 1 ? closeSurface : _revealSurface
    readonly property bool _morphLauncherActive: drawers ? drawers.morphLauncherActive : false
    readonly property int _morphDuration: root._morphLauncherActive ? MatusMotion.durationDefaultSpatial : MatusMotion.durationLong3
    readonly property bool _morphJellyActive: !root._isFloat && root.drawers && root.drawers.reveal && root.panelRevealProgress > 0 && !root._isSlide
    property bool _morphTransitionActive: false
    property real _morphAcrossSource: 0
    property real _morphAlongSource: 0
    readonly property real _resizeAcrossStretch: root._morphJellyActive ? resizeAcrossJelly.stretch : 1
    readonly property real _resizeAlongStretch: root._morphJellyActive ? resizeAlongJelly.stretch : 1
    readonly property real _blobStretch: _deformSurface ? _deformSurface.stretch : root._resizeAcrossStretch
    readonly property var _resizeMatrix: {
        const sAcross = root._resizeAcrossStretch
        const sAlong = root._resizeAlongStretch
        if (sAcross === 1 && sAlong === 1)
            return Qt.matrix4x4()
        const acrossMat = BlobJelly.matrixFor(root._panelWidth, root._panelHeight, !root._isVertical, root._dockAtStart, true, sAcross)
        if (sAlong === 1)
            return acrossMat
        const alongMat = root._isVertical ? Qt.matrix4x4(1, 0, 0, 0, 0, sAlong, 0, root._panelHeight * (1 - sAlong) / 2, 0, 0, 1, 0, 0, 0, 0, 1) : Qt.matrix4x4(sAlong, 0, 0, root._panelWidth * (1 - sAlong) / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        return alongMat.times(acrossMat)
    }
    readonly property real _across: (!root._isFloat && root.drawers && (root._isVertical ? root._panelHeight : root._panelWidth) > 0 && root.panelRevealProgress > 0) ? BlobJelly.jellyExtent(root._panelShapeExtent, root._roundedCornerRadius, root.panelRevealProgress) : 0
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

    on_PanelWidthChanged: {
        root._trackOpenWidth()
        if (root._morphTransitionActive && root._morphJellyActive) {
            if (root._isVertical)
                root._morphAcrossSource = root._panelWidth
            else
                root._morphAlongSource = root._panelWidth
        }
    }

    on_PanelHeightChanged: {
        if (root._morphTransitionActive && root._morphJellyActive) {
            if (root._isVertical)
                root._morphAlongSource = root._panelHeight
            else
                root._morphAcrossSource = root._panelHeight
        }
    }

    on_MorphLauncherActiveChanged: {
        if (root._morphJellyActive) {
            root._morphTransitionActive = true
            morphJellyTimer.restart()
        } else {
            root._morphTransitionActive = false
            morphJellyTimer.stop()
        }
    }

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
            duration: root._morphDuration
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on _panelHeight {
        enabled: !root._isSlide || root.panelRevealProgress >= 1

        MatusAnim {
            duration: root._morphDuration
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    MatusJellySurface {
        id: closeSurface

        source: root.drawers ? BlobJelly.closeDrive(root.drawers.reveal, root.panelRevealProgress) : 0
        driveGated: true
        dentEnabled: root.frameActive && root.drawers && !root._isFloat && !root.drawers.reveal && root._across <= 0
        dentX: root._isVertical ? (root._dockAtStart ? 0 : root.width) : (root.width / 2 + (root.drawers ? (root.drawers.orientationOffsetX || 0) : 0))
        dentY: root._isVertical ? (root.height / 2) : (root._dockAtTop ? 0 : root.height)
        dentReach: root._isVertical ? (root._panelHeight / 2) : (Math.max(root._panelWidth, root._lastOpenWidth) / 2)
        dentSlap: true
    }

    MatusJellySurface {
        id: drawerRevealJelly

        source: root._revealAcross
    }

    // Morph/resize wobble for merged dock <-> launcher transitions (ignores launcher search reflow)
    Timer {
        id: morphJellyTimer

        interval: root._morphDuration
        onTriggered: root._morphTransitionActive = false
    }

    MatusJelly {
        id: resizeAcrossJelly

        source: root._morphAcrossSource
        gain: 0.0025
        openGain: 0.0045
        maxStretch: 0.10
        stiffness: 240
        damping: 20
    }

    MatusJelly {
        id: resizeAlongJelly

        source: root._morphAlongSource
        gain: 0.002
        openGain: 0.0035
        maxStretch: 0.07
        stiffness: 240
        damping: 20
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

        width: root._isVertical ? root._panelWidth : (_pillWidth + 2 * root._roundedCornerRadius)
        height: root._isVertical ? root._panelHeight : root._panelShapeHeight
        x: root._isVertical ? (root._dockAtStart ? root._frameInset : (parent.width - width - root._frameInset)) : ((parent.width - width) / 2)
        y: root._isVertical ? ((parent.height - height) / 2) : (!root._dockAtTop ? (parent.height - height - root._frameInset) : root._frameInset)

        transform: Translate {
            id: drawerVisualsTransform

            x: root._isVertical ? (root._isFloat ? ((root._dockAtStart ? -1 : 1) * (1 - root.panelRevealProgress) * (root._panelWidth + root._frameInset + Math.round(10 * Theming.paddingMultiplier))) : 0) : (root.drawers ? root.drawers.orientationOffsetX : 0)
            y: !root._isVertical && root._isFloat ? ((root._dockAtTop ? -1 : 1) * (1 - root.panelRevealProgress) * (root._panelHeight + root._frameInset + Math.round(10 * Theming.paddingMultiplier))) : 0
        }

        Item {
            id: drawerShapes

            width: parent.width
            height: root._isVertical ? root._panelHeight : root._panelShapeHeight
            y: root._isVertical ? 0 : (!root._dockAtTop ? (parent.height - height) : 0)

            // Float mode capsule
            Rectangle {
                id: floatCapsule

                visible: root._isFloat
                y: root._isVertical ? 0 : (!root._dockAtTop ? (parent.height - height) : 0)
                anchors.horizontalCenter: parent.horizontalCenter
                width: root._panelWidth
                height: root._panelHeight
                radius: root._floatRadius
                color: Theming.liquidGlassActive ? "transparent" : Theming.surface
                border.width: Theming.liquidGlassActive ? 0 : Theming.shellBorderWidth
                border.color: Theming.shellBorderLayerColor

                MatusShellShadow {
                    active: root.panelRevealProgress > 0.001
                }

                MatusLiquidGlass {
                    anchors.fill: parent
                    visible: Theming.liquidGlassActive
                    radius: floatCapsule.radius
                    screenX: drawerVisuals.x + drawerVisualsTransform.x + floatCapsule.x
                    screenY: drawerVisuals.y + drawerVisualsTransform.y + drawerShapes.y + floatCapsule.y
                }
            }
        }
    }
}

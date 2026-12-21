pragma ComponentBehavior: Bound

import "Faces" as Faces
import QtQuick
import qs.Core
import qs.Components.Animations

// Entry point selecting and hosting the quick-toggle tile face for a given footprint.
Item {
    id: root

    required property var tileState

    // Grid footprint (columns x rows)
    property size gridSpan: Qt.size(1, 1)

    // Settled pixel bounds (post-gesture geometry, prevents mid-gesture format jumps)
    property size settledSize: Qt.size(root.width, root.height)

    // Live continuous morph & resize progress
    property real morphWideProgress: 0.0
    property real morphTallProgress: 0.0
    property vector2d resizeDirection: Qt.vector2d(0, 1)

    // Design tokens and cell metrics
    property real cornerRadius: Theming.radiusLg
    property real baseCellWidth: 98
    property real baseCellHeight: 56
    property real cellSpacing: 6
    property color colText: Theming.surfaceVariantOn
    property color colIcon: Theming.surfaceVariantOn
    property real expandedStatusTransparency: 0.3

    // Interaction states
    property bool editMode: false
    property bool isDragging: false

    readonly property int effectiveSizeW: Math.round(gridSpan.width)
    readonly property int effectiveSizeH: Math.round(gridSpan.height)
    readonly property bool isSquare: effectiveSizeW === 0
    readonly property bool isWide: effectiveSizeW > 1
    readonly property bool isTall: effectiveSizeH > 1
    readonly property bool isTallNarrow: effectiveSizeH > effectiveSizeW
    readonly property bool isOneByOne: (effectiveSizeW === 1 || effectiveSizeW === 0) && effectiveSizeH === 1
    readonly property bool isEndpoint: Boolean(tileState && tileState.endpointType && tileState.endpointType !== "")

    readonly property string resolvedFaceType: {
        if (!tileState)
            return "adaptive"

        if (root.isOneByOne)
            return "adaptive"

        if (root.effectiveSizeH === 1) {
            if (root.effectiveSizeW === 2)
                return "banner"
            if (root.effectiveSizeW >= 3)
                return "chip"
        }

        if (root.isSquare || root.effectiveSizeW === 1) {
            if (root.effectiveSizeH >= 3)
                return "spine"
        }

        if (root.isEndpoint && root.isTall)
            return "metric"

        if (root.effectiveSizeW === 2) {
            if (root.effectiveSizeH >= 3)
                return "poster"
        }

        return "adaptive"
    }

    readonly property Component resolvedFaceComponent: {
        switch (root.resolvedFaceType) {
        case "banner":
            return bannerFaceComp
        case "chip":
            return chipFaceComp
        case "spine":
            return spineFaceComp
        case "poster":
            return posterFaceComp
        case "metric":
            return metricFaceComp
        default:
            return adaptiveFaceComp
        }
    }

    signal toggled
    signal menuRequested
    signal iconClicked

    opacity: (tileState && tileState.available !== false) || root.editMode ? 1.0 : 0.45

    // Single flat face host: directly loads the resolved face without nesting
    Loader {
        id: faceLoader

        anchors.fill: parent
        sourceComponent: root.resolvedFaceComponent
        onLoaded: faceFade.restart()
    }

    MatusAnim {
        id: faceFade

        type: MatusAnim.FastEffects
        target: faceLoader
        property: "opacity"
        from: 0
        to: 1
    }

    Component {
        id: adaptiveFaceComp

        Faces.AdaptiveFace {
            anchors.fill: parent
            tileState: root.tileState
            morphWideProgress: root.morphWideProgress
            morphTallProgress: root.morphTallProgress
            resizeDirectionX: root.resizeDirection.x
            resizeDirectionY: root.resizeDirection.y
            baseCellHeight: root.baseCellHeight
            colText: root.colText
            colIcon: root.colIcon
            expandedStatusTransparency: root.expandedStatusTransparency
            editMode: root.editMode
            isOneByOne: root.isOneByOne
            onIconClicked: root.iconClicked()
        }
    }

    Component {
        id: metricFaceComp

        Faces.MetricFace {
            anchors.fill: parent
            tileState: root.tileState
            isTallNarrow: root.isTallNarrow
            settledWidth: root.settledSize.width
            settledHeight: root.settledSize.height
            baseCellHeight: root.baseCellHeight
            editMode: root.editMode
            onShapeToggled: root.toggled()
        }
    }

    Component {
        id: bannerFaceComp

        Faces.BannerFace {
            anchors.fill: parent
            tileState: root.tileState
            baseCellHeight: root.baseCellHeight
            buttonRadius: root.cornerRadius
            editMode: root.editMode
            onMainToggled: root.toggled()
            onAltActivated: root.menuRequested()
        }
    }

    Component {
        id: chipFaceComp

        Faces.ChipFace {
            anchors.fill: parent
            tileState: root.tileState
            baseCellHeight: root.baseCellHeight
            editMode: root.editMode
            onMainToggled: root.toggled()
            onAltActivated: root.menuRequested()
        }
    }

    Component {
        id: spineFaceComp

        Faces.SpineFace {
            anchors.fill: parent
            tileState: root.tileState
            baseCellHeight: root.baseCellHeight
            editMode: root.editMode
            onMainToggled: root.toggled()
            onAltActivated: root.menuRequested()
        }
    }

    Component {
        id: posterFaceComp

        Faces.PosterFace {
            anchors.fill: parent
            tileState: root.tileState
            baseCellHeight: root.baseCellHeight
            editMode: root.editMode
            onMainToggled: root.toggled()
            onAltActivated: root.menuRequested()
        }
    }
}

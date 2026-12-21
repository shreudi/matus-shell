pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    // Compute floor from bar metrics to avoid width -> implicitWidth -> width loop
    readonly property int minPillWidth: bars.barCount * bars.dotSize + (bars.barCount - 1) * bars.barSpacing + padH * 2
    readonly property int minPillHeight: bars.barCount * bars.dotSize + (bars.barCount - 1) * bars.barSpacing + padH * 2

    width: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : Math.max(minPillWidth, Math.round(MatusConfig.bar.widgets.audioVisualiser.pillWidth * Theming.paddingMultiplier))
    height: root.orientation === BarGeometry.Orientation.Vertical ? Math.max(minPillHeight, Math.round(MatusConfig.bar.widgets.audioVisualiser.pillWidth * Theming.paddingMultiplier)) : Theming.barPillHeight

    onClicked: {
        const action = MatusConfig.visualiser.clickAction
        if (action === "mediaPlayer")
            MatusOverlays.requestOverlay("mediaPlayer", "toggleWithAnchor", [root])
        else if (action === "dashboard")
            MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["music", root])
    }

    // Bars spread across the pill's inner axis as the pill widens.
    MatusCavaBars {
        id: bars

        orientation: root.orientation
        slotWidth: Math.max(bars.dotSize, (root.width - root.padH * 2 - (bars.barCount - 1) * bars.barSpacing) / bars.barCount)
        slotHeight: Math.max(bars.dotSize, (root.height - root.padH * 2 - (bars.barCount - 1) * bars.barSpacing) / bars.barCount)
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    }
}

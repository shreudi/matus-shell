pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Shared responsive wallpaper thumbnail grid with edge fade and themed scrollbar.
GridView {
    id: root

    readonly property int itemWidth: Math.max(0, cellWidth - Theming.spacingMd)
    readonly property int itemHeight: Math.max(0, cellHeight - Theming.spacingMd)
    readonly property int _desktopBreakpoint: Math.round(900 * Theming.paddingMultiplier)

    function cascadeTFor(index: int): real {
        return cascade.tFor(index)
    }

    function resetCascade(): void {
        cascade.reset()
    }

    function restartCascade(): void {
        cascade.restart()
    }

    clip: true
    flickableDirection: Flickable.VerticalFlick
    reuseItems: true
    leftMargin: Theming.spacingLg
    topMargin: Theming.spacingLg
    // Accounts for grid cell trailing spacingMd so right inset matches leftMargin
    rightMargin: Math.round(4 * Theming.spacingMultiplier)
    bottomMargin: Math.round(68 * Theming.paddingMultiplier)
    cellWidth: Math.max(1, Math.floor((width - leftMargin * 2 + Theming.spacingMd) / (width > _desktopBreakpoint ? 4 : 3)))
    cellHeight: Math.max(1, Math.floor(cellWidth * 0.58))
    layer.enabled: root.visible && root.contentHeight > root.height && root.visibleArea.yPosition > 0.001

    layer.effect: MatusFadeEffect {
        view: root
        fadeBottom: false
    }

    Component.onCompleted: {
        if (visible)
            Qt.callLater(cascade.restart)
    }

    onVisibleChanged: {
        if (visible)
            cascade.restart()
        else
            cascade.reset()
    }

    MatusCascade {
        id: cascade

        count: Math.min(20, Math.max(1, root.count))
    }

    ScrollBar.vertical: MatusScrollBar {
        thickness: Math.round(6 * Theming.paddingMultiplier)
        rightPadding: Math.round(5 * Theming.paddingMultiplier)
        implicitWidth: thickness + rightPadding
        topPadding: Math.round(28 * Theming.paddingMultiplier)
        bottomPadding: Math.round(12 * Theming.paddingMultiplier)
        z: 10
        flickable: root
    }

    MatusTrackpadWheel {
        flickable: root
    }
}

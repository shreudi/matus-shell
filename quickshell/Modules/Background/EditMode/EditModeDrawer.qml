pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Left-edge edit-mode sidebar dynamically loading section views like Hub chapters.
Item {
    id: root

    // Animated reveal scalar driven by MatusEditMode.drawerProgress
    property real progress: 0.0

    readonly property var _geometry: MatusEditMode.viewport
    readonly property real _drawerWidth: _geometry ? _geometry.drawerWidth : 0
    readonly property real _drawerHeight: _geometry ? _geometry.drawerHeight : 0
    readonly property real _filletSize: Math.round(30 * Theming.radiusMultiplier)
    readonly property real _targetX: _geometry ? _geometry.drawerX : 0
    readonly property real _targetY: _geometry ? _geometry.drawerY : 0
    readonly property real _clampedProgress: Math.max(0.0, Math.min(1.0, root.progress))
    readonly property var _sectionOrder: ["widgets", "bar", "dock"]

    property string _loadedSection: ""
    property string _pendingSection: ""
    property bool _transitioning: false

    function _sectionComponent(section: string): Component {
        if (section === "bar")
            return barDrawerComp
        if (section === "dock")
            return dockDrawerComp
        return widgetsDrawerComp
    }

    function _sectionIndex(section: string): int {
        return root._sectionOrder.indexOf(section)
    }

    function _openFullSettings(route: string): void {
        MatusEditMode.closeEditMode()
        MatusOverlays.requestOverlay("hub", "openRoute", [route])
    }

    function _applySection(section: string): void {
        root._loadedSection = section
        sectionLoader.sourceComponent = root._sectionComponent(section)
    }

    function _syncSection(animate: bool): void {
        const nextSection = MatusEditMode.drawerSection !== "" ? MatusEditMode.drawerSection : "widgets"
        if (root._loadedSection === nextSection && sectionLoader.sourceComponent !== null)
            return
        if (!animate || !root.visible || sectionLoader.sourceComponent === null) {
            switchAnim.stop()
            enterAnim.stop()
            sectionContainer.opacity = 1.0
            sectionSlide.y = 0
            root._transitioning = false
            root._applySection(nextSection)
            return
        }

        root._pendingSection = nextSection
        switchAnim.restart()
    }

    implicitWidth: root._drawerWidth
    implicitHeight: root._drawerHeight
    // Zero geometry while hidden so the chrome window mask contributes nothing
    width: root.visible ? implicitWidth : 0
    height: root.visible ? implicitHeight : 0
    // Slide in from left on drawerProgress, clamped so overshoot settles at target
    x: Math.round(root._targetX - (1.0 - root._clampedProgress) * (root._targetX + root._drawerWidth))
    y: root._targetY
    opacity: root._clampedProgress
    visible: opacity > 0.001

    Component.onCompleted: root._syncSection(false)

    Connections {
        function onDrawerSectionChanged() {
            root._syncSection(true)
        }

        target: MatusEditMode
    }

    ParallelAnimation {
        id: enterAnim

        MatusAnim {
            target: sectionContainer
            property: "opacity"
            to: 1.0
            type: MatusAnim.Emphasized
        }

        MatusAnim {
            target: sectionSlide
            property: "y"
            to: 0
            type: MatusAnim.Emphasized
        }
    }

    SequentialAnimation {
        id: switchAnim

        onStarted: root._transitioning = true

        MatusAnim {
            target: sectionContainer
            property: "opacity"
            to: 0.0
            type: MatusAnim.FastEffects
        }

        ScriptAction {
            script: {
                const nextSection = root._pendingSection
                const nextIdx = root._sectionIndex(nextSection)
                const prevIdx = root._sectionIndex(root._loadedSection)
                sectionSlide.y = (nextIdx >= prevIdx ? 1 : -1) * Math.round(24 * Theming.spacingMultiplier)
                root._applySection(nextSection)
                root._transitioning = false
                enterAnim.restart()
            }
        }
    }

    // Edge-connected sidebar silhouette with decoupled shadow (gotchas §23)
    Item {
        anchors.fill: parent
        layer.enabled: root.visible && MatusConfig.appearance.shadowsEnabled && !Theming.liquidGlassActive
        layer.smooth: true

        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
        }

        MatusConcavedRect {
            anchors.fill: parent
            visible: !Theming.liquidGlassActive
            color: Theming.shellSurface
            bodyX: 0
            bodyY: 0
            bodyWidth: width - root._filletSize
            bodyHeight: height
            topLeftRadius: 0
            bottomLeftRadius: 0
            topRightRadius: 0
            bottomRightRadius: 0
            fillets: root._filletSize <= 0 ? [] : [
                {
                    "x": width - root._filletSize,
                    "y": 0,
                    "size": root._filletSize,
                    "corner": MatusConcavedRect.CornerEnum.TopLeft
                },
                {
                    "x": width - root._filletSize,
                    "y": height - root._filletSize,
                    "size": root._filletSize,
                    "corner": MatusConcavedRect.CornerEnum.BottomLeft
                }
            ]
        }

        Item {
            x: 0
            y: 0
            width: parent.width - root._filletSize
            height: parent.height
            visible: Theming.liquidGlassActive

            MatusShellShadow {
                active: MatusConfig.appearance.shadowsEnabled
                radius: Theming.radiusLg
            }

            MatusLiquidGlass {
                anchors.fill: parent
                visible: Theming.liquidGlassActive
                topLeftRadius: 0
                bottomLeftRadius: 0
                topRightRadius: Theming.radiusLg
                bottomRightRadius: Theming.radiusLg
                screenX: root.x
                screenY: root.y
            }
        }
    }

    // Active section viewport swapped via Loader like Hub chapters
    Item {
        id: sectionContainer

        anchors.fill: parent
        anchors.leftMargin: Math.round(10 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.rightMargin: root._filletSize + Math.round(10 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(10 * Theming.paddingMultiplier)

        transform: Translate {
            id: sectionSlide
        }

        Loader {
            id: sectionLoader

            anchors.fill: parent
            asynchronous: true
        }
    }

    Component {
        id: widgetsDrawerComp

        EditWidgetsDrawer {
            onOpenFullSettings: route => root._openFullSettings(route)
        }
    }

    Component {
        id: barDrawerComp

        EditHubSectionDrawer {
            chapterSlug: "bar"
            title: "Status Bar"
            subtitle: "Layout, look & widgets"
            onOpenFullSettings: route => root._openFullSettings(route)
        }
    }

    Component {
        id: dockDrawerComp

        EditHubSectionDrawer {
            chapterSlug: "dock"
            title: "Dock & Launcher"
            subtitle: "Dock, launcher, look & icons"
            onOpenFullSettings: route => root._openFullSettings(route)
        }
    }
}

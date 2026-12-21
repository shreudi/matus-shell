pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Rows
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// illustrator for desktop live preview.
MatusConnectedRect {
    id: root

    property var tone: null
    property int activeCardIdx: 0
    property bool pageShown: true
    property bool _userInteracting: false
    property bool _isLayerBActive: false

    readonly property bool _isPageShown: pageShown && root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color accColor: effTone.acc
    readonly property color accOnColor: effTone.accOn
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on
    readonly property bool liveEnabled: MatusConfig.wallpaper.livePreview
    readonly property string previewMode: MatusConfig.wallpaper.previewTransition

    // Resolves 5 sample wallpapers centered on current wallpaper from local + WE library
    readonly property var sampleWalls: {
        const ready = _wallModel.status === FolderListModel.Ready
        const count = _wallModel.count
        const curPath = MatusWallpaperService.currentPath
        const weAvail = MatusWallpaperService.weAvailable
        const weList = MatusWallpaperService.weItems

        var all = []
        if (ready) {
            for (var i = 0; i < count; i++) {
                var u = _wallModel.get(i, "fileUrl")
                if (u)
                    all.push(u.toString())
            }
        }

        if (weAvail && weList) {
            for (var j = 0; j < weList.length; j++) {
                var it = weList[j]
                if (it && it.path)
                    all.push("file://" + it.path)
            }
        }

        if (all.length === 0)
            all.push(curPath || MatusWallpaperService.defaultPath())

        var curIdx = 0
        for (var k = 0; k < all.length; k++) {
            if (MatusWallpaperService.isCurrentWallpaper(all[k])) {
                curIdx = k
                break
            }
        }

        var n = all.length
        var def = MatusWallpaperService.defaultPath()
        var offsets = [0, 1, 2, -2, -1]
        var seen = {}
        var result = []
        for (var s = 0; s < offsets.length; s++) {
            var idx = ((curIdx + offsets[s]) % n + n) % n
            if (!seen[idx]) {
                seen[idx] = true
                result.push(all[idx])
            } else {
                result.push(def)
            }
        }
        return result
    }

    function triggerStageTransition(oldIdx, newIdx) {
        if (!root.liveEnabled)
            return
        const newPath = root.sampleWalls[newIdx] || ""
        if (!newPath)
            return
        const forward = ((newIdx - oldIdx + 5) % 5) <= 2
        var mode = root.previewMode
        if (mode === "random") {
            const choices = ["fade", "zoomIn", "zoomOut", "slide"]
            mode = choices[Math.floor(Math.random() * choices.length)]
        }

        const incoming = root._isLayerBActive ? layerA : layerB
        const outgoing = root._isLayerBActive ? layerB : layerA
        const incomingVisual = root._isLayerBActive ? visualA : visualB

        inAnim.stop()
        outAnim.stop()

        // Reset any interrupted zoom/slide transform on outgoing so it fades out cleanly
        outgoing.scale = 1.0
        if (mode !== "slide")
            outgoing.x = 0

        incomingVisual.path = newPath

        incoming.opacity = 0.0
        if (mode === "zoomIn") {
            incoming.scale = 0.88
            incoming.x = 0
        } else if (mode === "zoomOut") {
            incoming.scale = 1.12
            incoming.x = 0
        } else if (mode === "slide") {
            incoming.scale = 1.0
            incoming.x = forward ? Math.round(stageClip.width * 0.35) : -Math.round(stageClip.width * 0.35)
        } else {
            incoming.scale = 1.0
            incoming.x = 0
        }

        inOpacityAnim.to = 1.0
        inScaleAnim.to = 1.0
        inXAnim.to = 0
        inAnim.targetItem = incoming
        inAnim.start()

        outOpacityAnim.to = 0.0
        if (mode === "slide") {
            outXAnim.to = forward ? -Math.round(stageClip.width * 0.35) : Math.round(stageClip.width * 0.35)
        } else {
            outXAnim.to = 0
        }
        outAnim.targetItem = outgoing
        outAnim.start()

        root._isLayerBActive = !root._isLayerBActive
    }

    implicitWidth: parent ? parent.width : 0
    implicitHeight: mainCol.implicitHeight + Math.round(36 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    FolderListModel {
        id: _wallModel

        folder: MatusWallpaperService.effectiveDirectory
        nameFilters: {
            const stillExts = ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif"]
            const animatedExts = ["*.gif", "*.mp4", "*.m4v", "*.mkv", "*.webm", "*.mov", "*.avi"]
            return MatusConfig.wallpaper.parallaxEnabled ? stillExts : stillExts.concat(animatedExts)
        }
        showDirs: false
        showDotAndDotDot: false
        caseSensitive: false
        sortCaseSensitive: false
    }

    // Incoming transition animation
    ParallelAnimation {
        id: inAnim

        property Item targetItem: null

        NumberAnimation {
            id: inOpacityAnim

            target: inAnim.targetItem
            property: "opacity"
            duration: MatusMotion.durationLong1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }

        NumberAnimation {
            id: inScaleAnim

            target: inAnim.targetItem
            property: "scale"
            duration: MatusMotion.durationLong3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }

        NumberAnimation {
            id: inXAnim

            target: inAnim.targetItem
            property: "x"
            duration: MatusMotion.durationLong2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }

    // Outgoing transition animation
    ParallelAnimation {
        id: outAnim

        property Item targetItem: null

        NumberAnimation {
            id: outOpacityAnim

            target: outAnim.targetItem
            property: "opacity"
            duration: MatusMotion.durationMedium4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }

        NumberAnimation {
            id: outXAnim

            target: outAnim.targetItem
            property: "x"
            duration: MatusMotion.durationLong2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveStandardDecel
        }
    }

    // Auto-plays carousel cycling across wallpapers when live preview is enabled and page is shown
    Timer {
        id: autoPlayTimer

        interval: 2800
        running: root.liveEnabled && root.enabled && root._isPageShown && !root._userInteracting
        repeat: true
        onTriggered: {
            var oldIdx = root.activeCardIdx
            var newIdx = (root.activeCardIdx + 1) % 5
            root.triggerStageTransition(oldIdx, newIdx)
            root.activeCardIdx = newIdx
        }
    }

    // Resumes auto-play 4s after user interaction
    Timer {
        id: resumeTimer

        interval: 4000
        repeat: false
        onTriggered: root._userInteracting = false
    }

    ColumnLayout {
        id: mainCol

        anchors.fill: parent
        anchors.leftMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
        anchors.topMargin: Math.round(16 * Theming.paddingMultiplier)
        anchors.bottomMargin: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        // Viewport Stage
        Rectangle {
            id: stageFrame

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(165 * Theming.paddingMultiplier)
            radius: Math.round(14 * Theming.radiusMultiplier)
            color: "transparent"
            clip: true

            ClippingRectangle {
                id: stageClip

                anchors.fill: parent
                anchors.margins: 2
                radius: Math.round(12 * Theming.radiusMultiplier)
                color: "transparent"

                // Base container for two-layer live cross-fade/slide/zoom transitions
                Item {
                    id: stageLayersHost

                    anchors.fill: parent

                    // Fallback tonal gradient
                    Rectangle {
                        anchors.fill: parent
                        color: root.effTone.bg
                    }

                    // Layer A
                    Item {
                        id: layerA

                        anchors.fill: parent
                        opacity: root.liveEnabled ? 1.0 : 0.38

                        MatusWallVisual {
                            id: visualA

                            anchors.fill: parent
                            poster: true
                            decodeSize: Qt.size(640, 360)
                            path: root.sampleWalls[0] || ""
                        }
                    }

                    // Layer B
                    Item {
                        id: layerB

                        anchors.fill: parent
                        opacity: 0.0

                        MatusWallVisual {
                            id: visualB

                            anchors.fill: parent
                            poster: true
                            decodeSize: Qt.size(640, 360)
                            path: ""
                        }
                    }

                    // Darkening Scrim
                    Rectangle {
                        anchors.fill: parent
                        color: Theming.scrim
                        opacity: 0.30
                    }
                }

                // Floating WallpaperView.qml Carousel Mockup (5 cards: 16:9 main focus, 1:1 sides, 9:16 flanks)
                Rectangle {
                    id: miniCarouselContainer

                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: Math.round(10 * Theming.paddingMultiplier)
                    width: carouselRow.implicitWidth + Math.round(18 * Theming.paddingMultiplier)
                    height: Math.round(68 * Theming.paddingMultiplier)
                    radius: Math.round(16 * Theming.radiusMultiplier)
                    color: Theming.withAlpha(root.effTone.pill, 0.92)

                    Row {
                        id: carouselRow

                        anchors.centerIn: parent
                        spacing: Math.round(6 * Theming.spacingMultiplier)

                        Repeater {
                            model: 5

                            ClippingRectangle {
                                id: cardDelegate

                                required property int index

                                readonly property int slotOffset: index - 2
                                readonly property int wallIdx: (root.activeCardIdx + slotOffset + 5) % 5
                                readonly property string wallPath: root.sampleWalls[wallIdx] || ""
                                readonly property bool isCenter: slotOffset === 0
                                readonly property bool isMid: Math.abs(slotOffset) === 1

                                width: isCenter ? Math.round(92 * Theming.paddingMultiplier) : (isMid ? Math.round(52 * Theming.paddingMultiplier) : Math.round(28 * Theming.paddingMultiplier))
                                height: Math.round(52 * Theming.paddingMultiplier)
                                radius: Math.round((isCenter ? 12 : (isMid ? 8 : 6)) * Theming.radiusMultiplier)
                                color: root.effTone.row

                                MatusWallVisual {
                                    anchors.fill: parent
                                    poster: true
                                    decodeSize: Qt.size(240, 135)
                                    path: cardDelegate.wallPath
                                    opacity: cardDelegate.isCenter ? 1.0 : (cardDelegate.isMid ? 0.70 : 0.45)
                                }

                                // Filename pill (top-left) on the active wallpaper (matches WallpaperView.qml line 578)
                                Rectangle {
                                    visible: cardDelegate.isCenter
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: Math.round(4 * Theming.paddingMultiplier)
                                    height: Math.round(14 * Theming.paddingMultiplier)
                                    width: Math.min(nameText.implicitWidth + Math.round(8 * Theming.paddingMultiplier), parent.width - Math.round(24 * Theming.paddingMultiplier))
                                    radius: height / 2
                                    color: Theming.withAlpha(root.effTone.pill, 0.85)

                                    MatusText {
                                        id: nameText

                                        anchors.centerIn: parent
                                        text: {
                                            var p = cardDelegate.wallPath
                                            var fn = p.substring(p.lastIndexOf("/") + 1)
                                            return fn.length > 10 ? fn.substring(0, 8) + ".." : fn
                                        }
                                        size: Theming.fontSizeSmallest
                                        weight: MatusText.Weight.Medium
                                        color: root.effTone.on
                                    }
                                }

                                // Checkmark circle badge (top-right) on the active wallpaper (matches WallpaperView.qml line 560)
                                Rectangle {
                                    visible: cardDelegate.isCenter
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: Math.round(4 * Theming.paddingMultiplier)
                                    width: Math.round(14 * Theming.paddingMultiplier)
                                    height: width
                                    radius: width / 2
                                    color: root.accColor

                                    MatusIcon {
                                        anchors.centerIn: parent
                                        text: "check"
                                        font.pixelSize: Math.round(10 * Theming.paddingMultiplier)
                                        color: root.accOnColor
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root._userInteracting = true
                                        var oldIdx = root.activeCardIdx
                                        var newIdx = cardDelegate.wallIdx
                                        if (oldIdx !== newIdx) {
                                            root.triggerStageTransition(oldIdx, newIdx)
                                            root.activeCardIdx = newIdx
                                        }
                                        resumeTimer.restart()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Preview Transition Mode (using reusable HubOptionGrid)
        HubOptionGrid {
            Layout.fillWidth: true
            Layout.topMargin: Math.round(10 * Theming.spacingMultiplier)
            Layout.bottomMargin: Math.round(4 * Theming.spacingMultiplier)
            tone: root.effTone
            iconName: "motion_blur"
            title: "Preview Transition"
            rightText: "Live preview effect while browsing"
            columns: 5
            tileHeight: Math.round(90 * Theming.paddingMultiplier)
            currentValue: root.previewMode
            interactive: root.liveEnabled
            opacity: root.liveEnabled ? 1.0 : Theming.opacityDisabled
            model: [
                {
                    "label": "Fade",
                    "value": "fade",
                    "desc": "Smooth cross-fade",
                    "icon": "opacity"
                },
                {
                    "label": "Zoom in",
                    "value": "zoomIn",
                    "desc": "Scale up into view",
                    "icon": "zoom_in"
                },
                {
                    "label": "Zoom out",
                    "value": "zoomOut",
                    "desc": "Scale down into view",
                    "icon": "zoom_out"
                },
                {
                    "label": "Slide",
                    "value": "slide",
                    "desc": "Directional slide",
                    "icon": "swipe"
                },
                {
                    "label": "Random",
                    "value": "random",
                    "desc": "Dynamic mix",
                    "icon": "shuffle"
                }
            ]
            onSelected: val => {
                if (!root.liveEnabled)
                    return
                MatusConfig.wallpaper.previewTransition = val
                MatusLogger.log("Set", "Wallpaper preview transition: " + val)
                var oldIdx = root.activeCardIdx
                var newIdx = (root.activeCardIdx + 1) % 5
                root.triggerStageTransition(oldIdx, newIdx)
                root.activeCardIdx = newIdx
                resumeTimer.restart()
            }
        }
    }
}

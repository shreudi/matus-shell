pragma ComponentBehavior: Bound

import "QuickToggleCatalog.js" as QuickToggleCatalog
import "QuickToggleLayout.js" as QuickToggleLayout
import "../../../../../Core/MatusEqual.js" as MatusEqual
import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// 5-column bin-packed quick toggle grid with drag reorder, corner resize, and tray sections.
Item {
    id: root

    property var config: (MatusConfig.sidebar && MatusConfig.sidebar.quickToggles) ? MatusConfig.sidebar.quickToggles : null
    property var defaultPages: MatusConfig.defaultSidebarPages
    property bool editMode: false
    property bool isOpen: false
    property int columns: root.config ? (root.config.columns || 5) : 5
    property real spacing: Math.round(6 * Theming.spacingMultiplier)
    property real surfacePad: Math.round(12 * Theming.paddingMultiplier)
    readonly property int currentPage: 0
    property real baseCellHeight: Math.round(56 * Theming.paddingMultiplier)
    property int entranceTrigger: -1
    // Minimum surface height (0 = content height); caller passes the scroll viewport height so the card always fills the view
    property real minHeight: 0

    readonly property real baseCellWidth: {
        const panelWidth = root.width > 0 ? root.width : (root.parent ? root.parent.width : 450)
        const available = panelWidth - (root.surfacePad * 2) - (root.spacing * Math.max(0, root.columns - 1))
        return Math.floor(Math.max(1, available / Math.max(1, root.columns)))
    }

    readonly property real gridWidth: Math.max(0, (root.columns * root.baseCellWidth) + (Math.max(0, root.columns - 1) * root.spacing))

    readonly property list<string> compactToggleTypes: {
        const types = []
        const all = QuickToggleCatalog.allTypes()
        for (let i = 0; i < all.length; i++) {
            if (QuickToggleCatalog.kind(all[i]) === "slider")
                types.push(all[i])
        }
        return types
    }

    readonly property real compactRowHeight: Math.round(44 * Theming.paddingMultiplier)

    readonly property var gridMetrics: ({
            cellWidth: root.baseCellWidth,
            cellHeight: root.baseCellHeight,
            spacing: root.spacing,
            compactHeight: root.compactRowHeight,
            compactTypes: root.compactToggleTypes
        })

    property int layoutRevision: 0

    readonly property var rawConfigPages: {
        root.layoutRevision
        return root.config ? root.config.pages : null
    }

    readonly property var pages: {
        if (!MatusConfig.configLoaded)
            return [[]]
        const stored = root.rawConfigPages
        if (!stored || stored.length === 0)
            return [[]]
        const normalized = QuickToggleCatalog.normalizePages(stored, root.columns)
        return (normalized && normalized.length > 0) ? normalized : [[]]
    }

    readonly property var displayPages: root.pages

    readonly property var geometryPages: {
        if (!root.editController || !root.editController.active)
            return root.pages
        if (root.editController.mode === "resize" || root.editController.targetPage === root.editController.sourcePage)
            return root.editController.draftPages
        return root.pages
    }

    readonly property var packedPages: {
        const source = root.geometryPages || [[]]
        const result = []
        for (let i = 0; i < source.length; i++)
            result.push(QuickToggleLayout.pack(source[i] || [], root.columns, root.baseCellWidth, root.baseCellHeight, root.spacing))
        return result
    }

    readonly property var positionedPages: {
        const source = root.pages || [[]]
        const packed = root.packedPages || []
        const result = []
        for (let i = 0; i < source.length; i++)
            result.push(QuickToggleLayout.positionedItems(source[i] || [], packed[i] || {
                "rowsUsed": 0,
                "items": []
            }, root.gridMetrics))
        return result
    }

    readonly property bool isEmpty: !root.positionedPages || root.positionedPages.length === 0 || !root.positionedPages[0] || root.positionedPages[0].length === 0
    readonly property var _defaultNormalizedPages: QuickToggleCatalog.normalizePages(root.defaultPages, root.columns)
    readonly property bool layoutModified: {
        if (!MatusConfig.configLoaded)
            return false
        return !MatusEqual.pageListsEqual(root.pages, root._defaultNormalizedPages)
    }

    readonly property real emptyHeight: Math.round(180 * Theming.paddingMultiplier)
    readonly property real currentContentHeight: root.isEmpty ? root.emptyHeight : Math.max(root.pageHeight(0), root.editController ? root.editController.resizePreviewBottom : 0)
    readonly property real naturalHeight: root.currentContentHeight + root.surfacePad * 2

    readonly property var allUsedTypes: {
        const types = []
        const source = root.pages || []
        for (let p = 0; p < source.length; p++) {
            const page = source[p]
            if (!page || !Array.isArray(page))
                continue
            for (let i = 0; i < page.length; i++) {
                if (page[i] && page[i].type)
                    types.push(page[i].type)
            }
        }
        return types
    }

    readonly property var unusedToggles: {
        const all = QuickToggleCatalog.allTypes()
        const unused = all.filter(t => !root.allUsedTypes.includes(t))
        return unused.map(t => QuickToggleCatalog.item(t, t, undefined, undefined, root.columns))
    }

    property alias editController: editController

    readonly property var trayCategoryMeta: ({
            "connectivity": {
                "label": "Connectivity",
                "icon": "wifi"
            },
            "system": {
                "label": "System & tools",
                "icon": "tune"
            },
            "sliders": {
                "label": "Sliders",
                "icon": "linear_scale"
            }
        })

    readonly property real trayBadgeOverhang: 6
    readonly property real traySectionInset: root.trayBadgeOverhang + 4
    readonly property real traySectionHeaderHeight: Math.round(44 * Theming.paddingMultiplier)
    readonly property real trayCellWidth: Math.max(1, (root.gridWidth - 2 * root.traySectionInset - root.spacing * Math.max(0, root.columns - 1)) / Math.max(1, root.columns))

    property string trayExpandedSection: ""
    readonly property int traySectionDuration: MatusMotion.durationNormal

    readonly property var traySections: {
        if (!root.editMode)
            return []
        const sections = []
        const order = QuickToggleCatalog.categoryOrder()
        for (let c = 0; c < order.length; c++) {
            const id = order[c]
            const items = root.unusedToggles.filter(item => QuickToggleCatalog.category(item.type) === id)
            if (items.length === 0)
                continue
            const packed = QuickToggleLayout.pack(items, root.columns, root.trayCellWidth, root.baseCellHeight, root.spacing)
            const meta = root.trayCategoryMeta[id] || {
                "label": id,
                "icon": "category"
            }
            sections.push({
                "id": id,
                "label": meta.label,
                "icon": meta.icon,
                "items": QuickToggleLayout.positionedItems(items, packed, {
                    cellWidth: root.trayCellWidth,
                    cellHeight: root.baseCellHeight,
                    spacing: root.spacing,
                    compactHeight: root.compactRowHeight,
                    compactTypes: root.compactToggleTypes
                }),
                "height": root.packedHeight(packed)
            })
        }
        return sections
    }

    signal openDialogRequested(string dialogId)
    signal dispatchAfterCloseRequested(var actionFn)

    function resetLayout() {
        if (root.editController.active)
            root.editController.cancel()
        if (root.config)
            root.config.pages = root.defaultPages
        root.layoutRevision++
    }

    function packedHeight(packed) {
        const rows = packed ? packed.rowsUsed : 0
        if (rows === 0)
            return 0
        const rowHeights = QuickToggleLayout.rowPixelHeights(packed, root.gridMetrics)
        if (!rowHeights)
            return rows * (root.baseCellHeight + root.spacing) - root.spacing
        let total = 0
        for (let i = 0; i < rowHeights.length; i++)
            total += rowHeights[i] + root.spacing
        return Math.max(0, total - root.spacing)
    }

    function pageHeight(pageIndex) {
        if (pageIndex < 0 || pageIndex >= root.pages.length)
            return baseCellHeight
        const packedPage = packedPages[pageIndex]
        const rows = packedPage ? packedPage.rowsUsed : 0
        const rowHeights = QuickToggleLayout.rowPixelHeights(packedPage, root.gridMetrics)
        if (!rowHeights)
            return Math.max(baseCellHeight, rows * (baseCellHeight + spacing) - spacing)
        let total = 0
        for (let i = 0; i < rowHeights.length; i++)
            total += rowHeights[i] + spacing
        return Math.max(baseCellHeight, total - spacing)
    }

    function triggerEntrance() {
        root.entranceTrigger++
    }

    function toggleTraySection(sectionId) {
        root.trayExpandedSection = root.trayExpandedSection === sectionId ? "" : sectionId
    }

    implicitWidth: gridWidth + surfacePad * 2
    implicitHeight: editSurface.height

    onIsOpenChanged: {
        root.trayExpandedSection = ""
        if (!root.isOpen)
            return
        root.triggerEntrance()
        root.layoutRevision++
    }

    onEditModeChanged: {
        root.trayExpandedSection = ""
        if (!editMode && editController.active)
            editController.cancel()
    }

    onTraySectionsChanged: {
        if (root.traySections.length === 0)
            return
        if (root.trayExpandedSection !== "" && !root.traySections.some(section => section.id === root.trayExpandedSection))
            root.trayExpandedSection = ""
    }

    QuickToggleEditController {
        id: editController

        config: root.config
        persistedPages: root.pages
        columns: root.columns
        cellWidth: root.baseCellWidth
        cellHeight: root.baseCellHeight
        spacing: root.spacing
        reorderSettleMs: MatusMotion.durationDefaultEffects
    }

    Connections {
        function onCommitted() {
            root.layoutRevision++
        }

        target: editController
    }

    Connections {
        function onConfigLoadedChanged() {
            root.layoutRevision++
        }

        target: MatusConfig
    }

    // Single-paneled grid canvas
    Item {
        id: editSurface

        width: parent.width
        height: pageCanvas.height + root.surfacePad * 2

        Rectangle {
            anchors.fill: parent
            color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
            radius: Theming.radiusLg
        }

        // Fixed-size ClippingRectangle avoids FBO reallocation when editSurface animates height.
        Item {
            anchors.fill: parent
            clip: true

            ClippingRectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: Math.ceil(flowerShape.width * 0.68)
                height: Math.ceil(flowerShape.height * 0.62)
                color: "transparent"
                bottomLeftRadius: Theming.radiusLg

                MaterialShape {
                    id: flowerShape

                    width: Math.round(280 * Theming.paddingMultiplier)
                    height: width
                    x: -width * 0.32
                    y: 0
                    shape: MaterialShape.Shape.Flower
                    color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                    rotation: 30
                }
            }
        }

        Item {
            id: pageCanvas

            width: root.gridWidth
            height: Math.max(root.currentContentHeight, root.minHeight > 0 ? Math.max(0, root.minHeight - root.surfacePad * 2) : 0)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: root.surfacePad

            StableQuickToggleModel {
                id: pageToggleModel

                sourceValues: (root.positionedPages && root.positionedPages.length > 0) ? root.positionedPages[0] : []
            }

            Repeater {
                id: tileRepeater

                model: pageToggleModel

                delegate: QuickToggleDelegateChooser {
                    isOpen: root.isOpen
                    editMode: root.editMode
                    isUnused: false
                    baseCellWidth: root.baseCellWidth
                    baseCellHeight: root.baseCellHeight
                    cellSpacing: root.spacing
                    compactRowHeight: root.compactRowHeight
                    compactToggleTypes: root.compactToggleTypes
                    pageIndex: 0
                    gridColumns: root.columns
                    panel: root
                    gridRef: pageCanvas
                    entranceTrigger: root.entranceTrigger

                    onOpenDialogRequested: dialogId => root.openDialogRequested(dialogId)
                    onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
                }
            }

            // Calming quote shown when grid is empty
            Column {
                anchors.centerIn: parent
                spacing: Theming.spacingSm
                visible: root.isEmpty

                MatusIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "spa"
                    font.pixelSize: Theming.iconSizeXXl
                    color: Theming.withAlpha(Theming.primary, 0.7)
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Nothing to see here"
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.Medium
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                }

                MatusText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "All is calm. Take a quiet breath and enjoy the stillness."
                    size: Theming.fontSizeSmall
                    color: Theming.withAlpha(Theming.surfaceOn, 0.45)
                }
            }
        }
    }
}

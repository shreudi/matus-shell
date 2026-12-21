import QtQuick
import qs.Core
import qs.Modules.Bar

// Group container owning slot chrome for bar widgets (pills, segmented, none).
Item {
    id: root

    property color groupColor: Theming.barGroupColor
    property color groupOnColor: root.groupStyle === "none" ? Theming.surfaceOn : Theming.resolveBarGroupOnColor(MatusConfig.bar.groupColor)
    // Grouping mode: "pills" | "segmented" | "none".
    property string groupStyle: MatusConfig.bar.groupStyle
    // Duck-typed: true when the widget paints its own chrome outside segmented mode.
    property bool selfChrome: false
    property bool noChrome: false
    property int positionIndex: 0
    property int positionCount: 1
    property int orientation: 0
    default property alias content: contentHost.data

    readonly property bool merged: groupStyle === "segmented"
    readonly property bool chromeActive: !root.noChrome && (root.selfChrome ? root.merged : root.groupStyle !== "none")

    // Outer edges keep pill radius; inner seams collapse to midRadius.
    readonly property real fullRadius: orientation === BarGeometry.Orientation.Vertical ? (width / 2) : (height / 2)
    readonly property real midRadius: Theming.radiusSm
    readonly property real startRadius: !merged || positionCount <= 1 || positionIndex === 0 ? fullRadius : midRadius
    readonly property real endRadius: !merged || positionCount <= 1 || positionIndex === positionCount - 1 ? fullRadius : midRadius

    // Duck-typed chrome contract shared by MatusBarSection and IslandIdle.
    function bindWidget(item, logTag, widgetName) {
        if (!item) {
            root.selfChrome = false
            root.noChrome = false
            return
        }
        if ("selfChrome" in item)
            root.selfChrome = Qt.binding(() => item.selfChrome)
        else
            root.selfChrome = false
        if ("noChrome" in item)
            root.noChrome = Qt.binding(() => item.noChrome)
        else
            root.noChrome = false
        if ("groupColor" in item)
            item.groupColor = Qt.binding(() => root.groupColor)
        if ("groupOnColor" in item)
            item.groupOnColor = Qt.binding(() => root.groupOnColor)
        if ("groupStyle" in item)
            item.groupStyle = Qt.binding(() => root.groupStyle)
        if ("orientation" in item)
            item.orientation = Qt.binding(() => root.orientation)
        // Seam-aware slot corners so the widget's press ripple clips to the chrome shape.
        if (("slotStartRadius" in item) && ("slotEndRadius" in item)) {
            item.slotStartRadius = Qt.binding(() => root.startRadius)
            item.slotEndRadius = Qt.binding(() => root.endRadius)
        } else if (("slotStartRadius" in item) !== ("slotEndRadius" in item)) {
            MatusLogger.warn(logTag || "Bar", (widgetName || "Widget") + " declares only one of slotStartRadius/slotEndRadius")
        }
    }

    implicitWidth: contentHost.childrenRect.width
    implicitHeight: contentHost.childrenRect.height
    width: implicitWidth
    height: implicitHeight

    MatusBarChrome {
        anchors.fill: parent
        visible: root.chromeActive
        bgColor: root.groupColor
        hovered: slotHover.hovered
        rippleEnabled: false
        topLeftRadius: root.startRadius
        bottomLeftRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.endRadius : root.startRadius
        topRightRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.startRadius : root.endRadius
        bottomRightRadius: root.endRadius
    }

    // HoverHandler stays on low-z chrome so it never shadows widget MouseAreas.
    HoverHandler {
        id: slotHover
    }

    // Widget content host — children land here via the content alias
    Item {
        id: contentHost

        anchors.fill: parent
    }
}

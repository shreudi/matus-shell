pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Live schematic showing where the next tiled window opens for each Hyprland layout.
MatusConnectedRect {
    id: root

    property string tilingLayout: "dwindle"
    property var dwindle: ({})
    property var master: ({})
    property var scrolling: ({})

    readonly property real _mfact: Math.max(0.25, Math.min(0.8, Number(root.master?.mfact ?? 0.55)))
    readonly property string _orientation: String(root.master?.orientation ?? "left")
    readonly property string _newStatus: String(root.master?.newStatus ?? "slave")
    readonly property real _colWidth: Math.max(0.25, Math.min(1.0, Number(root.scrolling?.columnWidth ?? 0.5)))
    readonly property string _scrollDir: String(root.scrolling?.direction ?? "right")
    readonly property bool _preserveSplit: root.dwindle?.preserveSplit ?? true

    readonly property string _hintText: {
        if (root.tilingLayout === "master") {
            const side = root._newStatus === "master" ? "Master slot" : "Stack"
            return side + " · " + root._orientation + " orientation (" + Math.round(root._mfact * 100) + "% split)"
        }
        if (root.tilingLayout === "scrolling") {
            return "Appends " + root._scrollDir + " at " + Math.round(root._colWidth * 100) + "% column width"
        }
        return root._preserveSplit ? "Splits the focused pane cleanly and preserves orientation" : "Splits dynamically with the wider dimension"
    }

    implicitHeight: layoutCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

    ColumnLayout {
        id: layoutCol

        anchors.fill: parent
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        HubIllustratorHeader {
            icon: "space_dashboard"
            shape: MaterialShape.Shape.Cookie4Sided
            title: "Where the next window lands"
            subtitle: root._hintText
            tone: root.effTone
        }

        // Schematic viewport
        Rectangle {
            id: viewport

            readonly property real pad: Math.round(10 * Theming.paddingMultiplier)
            readonly property real gap: Math.round(6 * Theming.spacingMultiplier)
            readonly property real innerW: Math.max(0, width - pad * 2)
            readonly property real innerH: Math.max(0, height - pad * 2)

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(132 * Theming.paddingMultiplier)
            radius: Math.round(16 * Theming.radiusMultiplier)
            color: root.effTone.frame
            clip: true

            // Dwindle schematic
            Item {
                readonly property real halfW: (width - viewport.gap) * 0.5
                readonly property real halfH: (height - viewport.gap) * 0.5

                anchors.fill: parent
                anchors.margins: viewport.pad
                visible: root.tilingLayout === "dwindle"

                PaneSlot {
                    x: 0
                    y: 0
                    width: parent.halfW
                    height: parent.height
                    label: "1"
                    tone: root.effTone
                }

                PaneSlot {
                    x: parent.halfW + viewport.gap
                    y: 0
                    width: parent.halfW
                    height: parent.halfH
                    label: "2"
                    tone: root.effTone
                }

                PaneSlot {
                    x: parent.halfW + viewport.gap
                    y: parent.halfH + viewport.gap
                    width: root._preserveSplit ? (parent.halfW - viewport.gap) * 0.5 : parent.halfW
                    height: root._preserveSplit ? parent.halfH : (parent.halfH - viewport.gap) * 0.5
                    label: "3"
                    tone: root.effTone
                }

                PaneSlot {
                    x: root._preserveSplit ? (parent.halfW + viewport.gap + (parent.halfW - viewport.gap) * 0.5 + viewport.gap) : (parent.halfW + viewport.gap)
                    y: root._preserveSplit ? (parent.halfH + viewport.gap) : (parent.halfH + viewport.gap + (parent.halfH - viewport.gap) * 0.5 + viewport.gap)
                    width: root._preserveSplit ? (parent.halfW - viewport.gap) * 0.5 : parent.halfW
                    height: root._preserveSplit ? parent.halfH : (parent.halfH - viewport.gap) * 0.5
                    label: "+ New"
                    isNext: true
                    tone: root.effTone
                }
            }

            // Master schematic
            Item {
                readonly property bool isVert: root._orientation === "top" || root._orientation === "bottom"
                readonly property bool isCenter: root._orientation === "center"
                readonly property bool flip: root._orientation === "right" || root._orientation === "bottom"
                readonly property bool newIsMaster: root._newStatus === "master"
                readonly property real masterW: isVert ? width : (isCenter ? width * Math.max(0.32, Math.min(0.62, root._mfact)) : (width - viewport.gap) * root._mfact)
                readonly property real stackW: isVert ? width : (isCenter ? (width - masterW - viewport.gap * 2) * 0.5 : (width - masterW - viewport.gap))
                readonly property real masterH: isVert ? (height - viewport.gap) * root._mfact : height
                readonly property real stackH: isVert ? (height - masterH - viewport.gap) : height

                anchors.fill: parent
                anchors.margins: viewport.pad
                visible: root.tilingLayout === "master"

                // Master pane
                PaneSlot {
                    x: parent.isVert ? 0 : (parent.isCenter ? (parent.stackW + viewport.gap) : (parent.flip ? parent.stackW + viewport.gap : 0))
                    y: parent.isVert ? (parent.flip ? parent.stackH + viewport.gap : 0) : 0
                    width: parent.masterW
                    height: parent.masterH
                    label: parent.newIsMaster ? "+ New Master" : "Master"
                    isNext: parent.newIsMaster
                    tone: root.effTone
                }

                // Stack slot 1
                PaneSlot {
                    x: parent.isVert ? 0 : (parent.isCenter ? 0 : (parent.flip ? 0 : parent.masterW + viewport.gap))
                    y: parent.isVert ? (parent.flip ? 0 : parent.masterH + viewport.gap) : 0
                    width: parent.isVert ? (parent.stackW - viewport.gap) * 0.5 : parent.stackW
                    height: parent.isVert ? parent.stackH : (parent.stackH - viewport.gap) * 0.5
                    label: "1"
                    tone: root.effTone
                }

                // Stack slot 2 (or next window)
                PaneSlot {
                    x: parent.isVert ? ((parent.stackW - viewport.gap) * 0.5 + viewport.gap) : (parent.isCenter ? (parent.stackW + parent.masterW + viewport.gap * 2) : (parent.flip ? 0 : parent.masterW + viewport.gap))
                    y: parent.isVert ? (parent.flip ? 0 : parent.masterH + viewport.gap) : (parent.isCenter ? 0 : (parent.stackH - viewport.gap) * 0.5 + viewport.gap)
                    width: parent.isVert ? (parent.stackW - viewport.gap) * 0.5 : parent.stackW
                    height: parent.isVert ? parent.stackH : (parent.isCenter ? parent.stackH : (parent.stackH - viewport.gap) * 0.5)
                    label: parent.newIsMaster ? "2" : "+ New"
                    isNext: !parent.newIsMaster
                    tone: root.effTone
                }
            }

            // Scrolling schematic
            Item {
                readonly property real colW: Math.max(Math.round(52 * Theming.paddingMultiplier), (width - viewport.gap) * Math.min(root._colWidth, 0.72))
                readonly property bool isVert: root._scrollDir === "down" || root._scrollDir === "up"
                readonly property bool isReverse: root._scrollDir === "left" || root._scrollDir === "up"
                readonly property real rowH: Math.max(Math.round(28 * Theming.paddingMultiplier), (height - viewport.gap) * Math.min(root._colWidth, 0.65))

                anchors.fill: parent
                anchors.margins: viewport.pad
                visible: root.tilingLayout === "scrolling"

                PaneSlot {
                    x: parent.isVert ? 0 : (parent.isReverse ? (parent.width - parent.colW) : 0)
                    y: parent.isVert ? (parent.isReverse ? (parent.height - parent.rowH) : 0) : 0
                    width: parent.isVert ? parent.width : parent.colW
                    height: parent.isVert ? parent.rowH : parent.height
                    label: "1"
                    tone: root.effTone
                }

                PaneSlot {
                    x: parent.isVert ? 0 : (parent.isReverse ? (parent.width - parent.colW * 2 - viewport.gap) : (parent.colW + viewport.gap))
                    y: parent.isVert ? (parent.isReverse ? (parent.height - parent.rowH * 2 - viewport.gap) : (parent.rowH + viewport.gap)) : 0
                    width: parent.isVert ? parent.width : parent.colW
                    height: parent.isVert ? parent.rowH : parent.height
                    label: "+ New"
                    isNext: true
                    tone: root.effTone
                }

                // Overflow indicator arrow
                MatusIcon {
                    visible: !parent.isVert
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.isReverse ? Math.round(4 * Theming.paddingMultiplier) : (parent.width - width - Math.round(4 * Theming.paddingMultiplier))
                    text: parent.isReverse ? "chevron_left" : "chevron_right"
                    color: Theming.withAlpha(root.effTone.on, 0.45)
                    font.pixelSize: Theming.iconSizeSm
                }
            }
        }
    }

    component PaneSlot: Rectangle {
        id: slot

        property string label: ""
        property bool isNext: false
        property var tone: null

        radius: Math.round(10 * Theming.radiusMultiplier)
        color: slot.isNext ? slot.tone.acc : Theming.withAlpha(slot.tone.on, 0.12)

        MatusText {
            anchors.centerIn: parent
            text: slot.label
            color: slot.isNext ? slot.tone.accOn : slot.tone.on
            size: Math.round(11 * Theming.fontMultiplier)
            weight: slot.isNext ? MatusText.Weight.Bold : MatusText.Weight.Medium
        }

        Behavior on x {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on y {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on width {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on height {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }
}

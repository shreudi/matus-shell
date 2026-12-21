import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Overlays
import qs.Components.Shapes
import qs.Components.Visual

MatusConnectedRect {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property string iconActiveName: ""
    property bool showIconCircle: true
    property int iconShape: MaterialShape.Shape.Cookie4Sided
    property bool expanded: false
    property bool soundEnabled: true
    default property alias innerContent: detailHost.sourceComponent
    property alias source: detailHost.source
    property alias sourceComponent: detailHost.sourceComponent

    readonly property real outerRadius: Theming.radiusLg
    readonly property real innerRadius: Theming.radiusSm

    standaloneRadius: Theming.radiusLg

    isPressed: root.enabled && !root.expanded && headerMa.containsPress
    scale: (root.enabled && !root.expanded) ? (headerMa.containsPress ? 0.96 : (headerMa.containsMouse ? 1.01 : 1.0)) : 1.0
    z: (root.enabled && !root.expanded && (headerMa.containsMouse || headerMa.containsPress)) ? 1 : 0
    transformOrigin: Item.Center

    topLeftRadius: (root.isPressed || root._prevPressed) ? root.pressRadius : (!root.connected || (root.first && root.last) ? root.outerRadius : (root.first ? root.outerRadius : root.innerRadius))
    topRightRadius: (root.isPressed || root._prevPressed) ? root.pressRadius : (!root.connected || (root.first && root.last) ? root.outerRadius : (root.first ? root.outerRadius : root.innerRadius))
    bottomLeftRadius: (root.isPressed || root._nextPressed) ? root.pressRadius : (!root.connected || (root.first && root.last) ? root.outerRadius : (root.last ? root.outerRadius : root.innerRadius))
    bottomRightRadius: (root.isPressed || root._nextPressed) ? root.pressRadius : (!root.connected || (root.first && root.last) ? root.outerRadius : (root.last ? root.outerRadius : root.innerRadius))

    height: implicitHeight
    implicitWidth: Math.round(200 * Theming.paddingMultiplier)
    implicitHeight: layoutCol.implicitHeight
    clip: true

    Layout.fillWidth: true

    Behavior on scale {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Column {
        id: layoutCol

        width: parent.width
        spacing: 0

        // Header Item (clickable)
        Item {
            id: headerItem

            width: parent.width
            height: (root.subtitle !== "" && !headerLayout._compact) ? Theming.rowHeightTall : Theming.rowHeight

            MatusRowLayout {
                id: headerLayout

                anchors.fill: parent
                z: 1
                tone: root.effTone
                title: root.title
                subtitle: root.subtitle
                iconName: root.iconName
                iconActiveName: root.iconActiveName
                active: root.expanded
                showIconCircle: root.showIconCircle
                iconShape: root.iconShape

                rightChildren: [
                    MatusIcon {
                        text: "expand_more"
                        color: root.expanded ? (root.effTone ? root.effTone.acc : Theming.primary) : (root.effTone ? Theming.withAlpha(root.effTone.on, Theming.opacitySecondary) : Theming.surfaceVariantOn)
                        font.pixelSize: Theming.iconSizeSm
                        rotation: root.expanded ? 180 : 0

                        Behavior on rotation {
                            MatusAnim {
                                type: MatusAnim.StandardSmall
                            }
                        }

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                ]
            }

            // Hover overlay
            Rectangle {
                anchors.fill: parent
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.expanded ? 0 : root.bottomLeftRadius
                bottomRightRadius: root.expanded ? 0 : root.bottomRightRadius
                color: headerMa.containsMouse ? Theming.withAlpha(root.effTone ? root.effTone.on : Theming.surfaceOn, Theming.opacityHover) : "transparent"

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            // Click ripple
            MatusRipple {
                id: ripple

                anchors.fill: parent
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.expanded ? 0 : root.bottomLeftRadius
                bottomRightRadius: root.expanded ? 0 : root.bottomRightRadius
                clip: true
                rippleColor: root.effTone ? root.effTone.acc : Theming.primary
            }

            // Header MouseArea
            MouseArea {
                id: headerMa

                anchors.fill: parent
                enabled: root.enabled
                hoverEnabled: true
                cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: function (mouse) {
                    ripple.triggerRipple(mouse.x, mouse.y)
                }
                onClicked: {
                    if (root.soundEnabled)
                        MatusSoundService.playUi("ui-click")
                    root.expanded = !root.expanded
                }
            }
        }

        // Detail Host
        MatusDetailHost {
            id: detailHost

            width: parent.width
            expanded: root.expanded
            detailHeight: -1
        }
    }
}

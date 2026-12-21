pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// M3 expressive segmented button.
Item {
    id: root

    enum Mode {
        TextAndIcon,
        TextOnly,
        IconOnly
    }

    property var model: []
    property int currentIndex: 0
    property int mode: MatusConnectedButton.Mode.TextAndIcon
    property real buttonHeight: Theming.rowHeightSlim
    property real fontSize: Theming.fontSizeNormal
    property real iconSize: Theming.iconSizeSm
    property bool bounce: true
    property real paddingH: Math.round(14 * Theming.paddingMultiplier)
    property real bounceExpand: Math.round(12 * Theming.paddingMultiplier)
    property real bounceCompress: Math.round(6 * Theming.paddingMultiplier)
    property var tone: null
    property bool soundEnabled: true
    property bool fillWidth: false

    readonly property bool isConnectedButton: true
    readonly property int _segmentCount: Math.max(1, root.model.length)
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _activeColor: root.effTone ? root.effTone.acc : Theming.primary
    readonly property color _activeColorOn: root.effTone ? root.effTone.accOn : Theming.primaryOn
    readonly property color _inactiveColor: root.effTone ? root.effTone.bg : Theming.secondaryContainer
    readonly property color _inactiveColorOn: root.effTone ? root.effTone.on : Theming.secondaryContainerOn

    signal selected(int index)

    implicitHeight: root.buttonHeight
    implicitWidth: root.fillWidth ? 0 : row.implicitWidth

    Row {
        id: row

        property int pressedIndex: -1

        anchors.fill: parent
        spacing: 2

        Repeater {
            model: root.model

            delegate: Rectangle {
                id: segment

                required property var modelData
                required property int index

                readonly property bool isSelected: index === root.currentIndex
                readonly property bool isPressed: row.pressedIndex === index
                readonly property bool isNeighborPressed: root.bounce && row.pressedIndex >= 0 && Math.abs(index - row.pressedIndex) === 1
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === root.model.length - 1

                readonly property string labelText: typeof modelData === "string" ? modelData : (modelData.text ?? "")
                readonly property string iconName: typeof modelData === "object" && modelData.icon ? modelData.icon : ""
                readonly property bool hasIcon: iconName !== ""
                readonly property bool showIcon: (root.mode === MatusConnectedButton.Mode.TextAndIcon || root.mode === MatusConnectedButton.Mode.IconOnly) && hasIcon
                readonly property bool showText: (root.mode === MatusConnectedButton.Mode.TextAndIcon || root.mode === MatusConnectedButton.Mode.TextOnly) && labelText !== ""

                readonly property real _equalWidth: (row.width - row.spacing * (root._segmentCount - 1)) / root._segmentCount
                readonly property real baseWidth: root.fillWidth ? Math.max(0, segment._equalWidth) : (contentRow.implicitWidth + root.paddingH * 2)
                readonly property real targetWidth: {
                    if (root.fillWidth || !root.bounce)
                        return baseWidth
                    if (isPressed)
                        return baseWidth + (isFirst || isLast ? root.bounceExpand * 0.75 : root.bounceExpand)
                    if (isNeighborPressed)
                        return Math.max(16 * Theming.paddingMultiplier, baseWidth - root.bounceCompress)
                    return baseWidth
                }

                readonly property real pillRadius: height / 2
                readonly property real pressedRadius: Theming.radiusSm
                readonly property real leftEndRadius: isFirst || isSelected ? pillRadius : Theming.radiusTrack
                readonly property real rightEndRadius: isLast || isSelected ? pillRadius : Theming.radiusTrack

                width: targetWidth
                height: root.height - row.spacing
                y: row.spacing / 2

                topLeftRadius: isPressed ? pressedRadius : leftEndRadius
                bottomLeftRadius: isPressed ? pressedRadius : leftEndRadius
                topRightRadius: isPressed ? pressedRadius : rightEndRadius
                bottomRightRadius: isPressed ? pressedRadius : rightEndRadius

                scale: isPressed ? 0.96 : (segmentMouse.containsMouse ? 1.01 : 1.0)

                color: {
                    if (isSelected) {
                        if (segmentMouse.containsPress)
                            return Theming.mix(root._activeColorOn, root._activeColor, Theming.opacityPress)
                        if (segmentMouse.containsMouse)
                            return Theming.mix(root._activeColorOn, root._activeColor, Theming.opacityHover)
                        return root._activeColor
                    } else {
                        if (segmentMouse.containsPress)
                            return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityPress)
                        if (segmentMouse.containsMouse)
                            return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityHover)
                        return root._inactiveColor
                    }
                }

                RowLayout {
                    id: contentRow

                    anchors.centerIn: parent
                    width: root.fillWidth ? Math.min(implicitWidth, Math.max(0, segment.width - root.paddingH)) : implicitWidth
                    spacing: Theming.spacingSm

                    MatusIcon {
                        visible: segment.showIcon
                        text: segment.iconName
                        fill: (segment.isSelected || segment.isPressed) ? 1 : 0
                        color: segment.isSelected ? root._activeColorOn : root._inactiveColorOn
                        font.pixelSize: root.iconSize
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }

                        Behavior on fill {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }
                    }

                    MatusText {
                        id: label

                        visible: segment.showText
                        text: segment.labelText
                        color: segment.isSelected ? root._activeColorOn : root._inactiveColorOn
                        size: root.fontSize
                        weight: MatusText.Weight.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        Layout.fillWidth: root.fillWidth
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }

                MatusRipple {
                    id: ripple

                    anchors.fill: parent
                    rippleColor: isSelected ? root._activeColorOn : root._inactiveColorOn
                    topLeftRadius: segment.topLeftRadius
                    topRightRadius: segment.topRightRadius
                    bottomLeftRadius: segment.bottomLeftRadius
                    bottomRightRadius: segment.bottomRightRadius
                }

                MouseArea {
                    id: segmentMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: function (mouse) {
                        row.pressedIndex = segment.index
                        ripple.triggerRipple(mouse.x, mouse.y)
                    }
                    onReleased: {
                        if (row.pressedIndex === segment.index)
                            row.pressedIndex = -1
                        ripple.fadeRipple()
                    }
                    onCanceled: {
                        if (row.pressedIndex === segment.index)
                            row.pressedIndex = -1
                        ripple.fadeRipple()
                    }
                    onClicked: {
                        if (root.soundEnabled)
                            MatusSoundService.playUi("ui-click")
                        root.selected(index)
                    }
                }

                Behavior on width {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on topLeftRadius {
                    MatusAnim {
                        type: MatusAnim.EmphasizedSmall
                    }
                }

                Behavior on topRightRadius {
                    MatusAnim {
                        type: MatusAnim.EmphasizedSmall
                    }
                }

                Behavior on bottomLeftRadius {
                    MatusAnim {
                        type: MatusAnim.EmphasizedSmall
                    }
                }

                Behavior on bottomRightRadius {
                    MatusAnim {
                        type: MatusAnim.EmphasizedSmall
                    }
                }
            }
        }
    }
}

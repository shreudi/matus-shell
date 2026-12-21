pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

    enum Type {
        Filled,
        Tonal
    }

    enum Mode {
        TextAndIcon,
        TextOnly,
        IconOnly
    }

    property var model: []
    property int currentIndex: 0
    property int type: MatusSplitButton.Type.Filled
    property int mode: MatusSplitButton.Mode.TextAndIcon
    property bool menuOnTop: false
    property bool leftOpensMenu: true
    property real menuWidth: 0
    property real customWidth: 0
    property real buttonHeight: Theming.rowHeightSlim
    property real fontSize: Theming.fontSizeNormal
    property real iconSize: Theming.iconSizeSm
    property real iconFill: 1.0
    property bool expanded: false
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)
    property var tone: null
    property bool soundEnabled: true

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property bool hovered: (leftMouse.containsMouse || rightMouse.containsMouse) && enabled
    readonly property var currentItem: model.length > currentIndex ? model[currentIndex] : null
    readonly property string currentText: itemText(currentItem, true)
    readonly property string currentIcon: itemIcon(currentItem, true)
    readonly property bool showCurrentIcon: (mode === MatusSplitButton.Mode.TextAndIcon || mode === MatusSplitButton.Mode.IconOnly) && currentIcon !== ""
    readonly property bool showCurrentText: (mode === MatusSplitButton.Mode.TextAndIcon || mode === MatusSplitButton.Mode.TextOnly) && currentText !== ""

    readonly property color bgColor: type === MatusSplitButton.Type.Filled ? (root.effTone ? root.effTone.acc : Theming.primary) : (root.effTone ? root.effTone.bg : Theming.secondaryContainer)
    readonly property color fgColor: type === MatusSplitButton.Type.Filled ? (root.effTone ? root.effTone.accOn : Theming.primaryOn) : (root.effTone ? root.effTone.on : Theming.secondaryContainerOn)
    readonly property color disabledBgColor: Theming.withAlpha(Theming.surfaceOn, 0.12)
    readonly property color disabledFgColor: Theming.withAlpha(Theming.surfaceOn, Theming.opacityDisabled)

    signal selected(int index)
    signal actionClicked

    function itemText(item, preferActive) {
        if (!item)
            return ""
        if (typeof item === "string")
            return item
        return preferActive && item.activeText ? item.activeText : (item.text || "")
    }

    function itemIcon(item, preferActive) {
        if (!item || typeof item !== "object")
            return ""
        return preferActive && item.activeIcon ? item.activeIcon : (item.icon || "")
    }

    implicitHeight: buttonHeight
    implicitWidth: row.implicitWidth + row.spacing
    width: customWidth > 0 ? customWidth : implicitWidth

    onVisibleChanged: if (!visible && expanded)
        expanded = false
    onEnabledChanged: if (!enabled && expanded)
        expanded = false

    Row {
        id: row

        anchors.left: root.customWidth > 0 ? parent.left : undefined
        anchors.right: root.customWidth > 0 ? parent.right : undefined
        anchors.centerIn: root.customWidth > 0 ? undefined : parent
        spacing: 2

        // Left half (action / active display)
        Rectangle {
            id: leftHalf

            readonly property bool hovered: root.enabled && leftMouse.containsMouse && !leftMouse.containsPress

            z: leftMouse.containsMouse ? 1 : 0
            width: root.customWidth > 0 ? (root.customWidth - rightHalf.width - row.spacing) : (leftContent.implicitWidth + Theming.spacingMd * 2)
            height: root.buttonHeight
            topLeftRadius: height / 2
            bottomLeftRadius: height / 2
            topRightRadius: Theming.radiusTrack
            bottomRightRadius: Theming.radiusTrack
            color: {
                if (!root.enabled)
                    return root.disabledBgColor
                if (leftMouse.containsPress)
                    return Theming.mix(root.fgColor, root.bgColor, Theming.opacityPress)
                if (leftMouse.containsMouse)
                    return Theming.mix(root.fgColor, root.bgColor, Theming.opacityHover)
                return root.bgColor
            }
            scale: (root.nudgeOnHover && root.enabled) ? (leftMouse.containsPress ? root.pressScale : (leftMouse.containsMouse ? root.hoverScale : 1.0)) : 1.0
            transformOrigin: Item.Center

            transform: Translate {
                y: (root.nudgeOnHover && root.enabled) ? (leftMouse.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (leftMouse.containsMouse ? root.nudgeY : 0)) : 0

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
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

            RowLayout {
                id: leftContent

                anchors.left: root.customWidth > 0 ? parent.left : undefined
                anchors.right: root.customWidth > 0 ? parent.right : undefined
                anchors.leftMargin: root.customWidth > 0 ? Theming.spacingMd : 0
                anchors.rightMargin: root.customWidth > 0 ? Theming.spacingMd : 0
                anchors.centerIn: root.customWidth > 0 ? undefined : parent
                anchors.verticalCenter: root.customWidth > 0 ? parent.verticalCenter : undefined
                spacing: Theming.spacingSm

                MatusIcon {
                    visible: root.showCurrentIcon
                    text: root.currentIcon
                    color: root.enabled ? root.fgColor : root.disabledFgColor
                    font.pixelSize: root.iconSize
                    fill: root.iconFill
                    Layout.alignment: Qt.AlignVCenter

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }

                MatusText {
                    visible: root.showCurrentText
                    text: root.currentText
                    color: root.enabled ? root.fgColor : root.disabledFgColor
                    size: root.fontSize
                    weight: MatusText.Weight.DemiBold
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: root.customWidth > 0
                    elide: root.customWidth > 0 ? Text.ElideRight : Text.ElideNone
                    horizontalAlignment: Text.AlignHCenter

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }

            MouseArea {
                id: leftMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.enabled
                onClicked: {
                    if (root.soundEnabled)
                        MatusSoundService.playUi("ui-click")
                    root.actionClicked()
                    if (root.leftOpensMenu)
                        root.expanded = !root.expanded
                }
            }
        }

        // Right half (chevron toggle)
        Rectangle {
            id: rightHalf

            readonly property real fullRadius: height / 2

            z: rightMouse.containsMouse ? 1 : 0
            width: root.buttonHeight
            height: root.buttonHeight
            topLeftRadius: root.expanded ? fullRadius : Theming.radiusTrack
            bottomLeftRadius: root.expanded ? fullRadius : Theming.radiusTrack
            topRightRadius: fullRadius
            bottomRightRadius: fullRadius
            color: {
                if (!root.enabled)
                    return root.disabledBgColor
                if (rightMouse.containsPress)
                    return Theming.mix(root.fgColor, root.bgColor, Theming.opacityPress)
                if (rightMouse.containsMouse)
                    return Theming.mix(root.fgColor, root.bgColor, Theming.opacityHover)
                return root.bgColor
            }
            scale: (root.nudgeOnHover && root.enabled) ? (rightMouse.containsPress ? root.pressScale : (rightMouse.containsMouse ? root.hoverScale : 1.0)) : 1.0
            transformOrigin: Item.Center

            transform: Translate {
                y: (root.nudgeOnHover && root.enabled) ? (rightMouse.containsPress ? Math.round(1 * Theming.paddingMultiplier) : (rightMouse.containsMouse ? root.nudgeY : 0)) : 0

                Behavior on y {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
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

            Behavior on bottomLeftRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "expand_more"
                color: root.enabled ? root.fgColor : root.disabledFgColor
                font.pixelSize: root.iconSize
                fill: root.iconFill
                rotation: root.expanded ? 180 : 0

                Behavior on rotation {
                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MouseArea {
                id: rightMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.enabled
                onClicked: {
                    if (root.soundEnabled)
                        MatusSoundService.playUi("ui-click")
                    root.expanded = !root.expanded
                }
            }
        }
    }

    // Flyout menu (Loader-gated so QsWindow.contentItem isn't read during PanelWindow creation)
    Loader {
        active: root.expanded
        visible: active

        sourceComponent: Component {
            Item {
                id: menuLayer

                parent: rightHalf.QsWindow.contentItem
                anchors.fill: parent
                z: 9999

                // Track item-chain geometry so the menu follows scroll, reflow, and resize.
                TransformWatcher {
                    id: watcher

                    a: rightHalf.QsWindow.contentItem
                    b: rightHalf
                }

                // Full-screen dismiss handler
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: root.expanded = false
                }

                // Menu card
                Item {
                    id: menuCard

                    readonly property real effectiveWidth: root.menuWidth > 0 ? root.menuWidth : Math.max(root.implicitWidth, measuredContentWidth, 200)
                    readonly property real measuredContentWidth: widestText.implicitWidth + root.iconSize * 2 + Theming.spacingSm * 5

                    // menuOnTop forces above; otherwise auto-flips above when the
                    // menu would overflow the window bottom
                    readonly property bool opensUp: {
                        const _transform = watcher.transform
                        // force binding re-eval on transform change
                        if (root.menuOnTop)
                            return true
                        var ci = rightHalf.QsWindow.contentItem
                        if (!ci)
                            return false
                        return rightHalf.mapToItem(ci, 0, rightHalf.height).y + Theming.spacingSm + height > ci.height
                    }

                    x: {
                        const _transform = watcher.transform
                        // force binding re-eval on transform change
                        var ci = rightHalf.QsWindow.contentItem
                        if (!ci)
                            return 0

                        var pos = rightHalf.mapToItem(ci, rightHalf.width, 0)
                        return Math.max(Theming.spacingSm, Math.min(pos.x - width, ci.width - width - Theming.spacingSm))
                    }
                    y: {
                        const _transform = watcher.transform
                        // force binding re-eval on transform change
                        var ci = rightHalf.QsWindow.contentItem
                        if (!ci)
                            return 0

                        if (opensUp)
                            return rightHalf.mapToItem(ci, 0, 0).y - height - Theming.spacingSm
                        return rightHalf.mapToItem(ci, 0, rightHalf.height).y + Theming.spacingSm
                    }
                    width: menuCard.effectiveWidth
                    height: menuContent.implicitHeight + Theming.spacingSm * 2
                    opacity: 0

                    Component.onCompleted: {
                        menuCard.opacity = 1
                        menuScale.yScale = 1
                    }

                    transform: Scale {
                        id: menuScale

                        origin.y: menuCard.opensUp ? menuCard.height : 0
                        yScale: 0.1

                        Behavior on yScale {
                            MatusAnim {
                                type: MatusAnim.FastSpatial
                            }
                        }
                    }

                    Behavior on opacity {
                        MatusAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    MatusText {
                        id: widestText

                        visible: false
                        size: root.fontSize
                        weight: MatusText.Weight.Medium
                        text: {
                            var widest = ""
                            for (var i = 0; i < root.model.length; i++) {
                                var t = typeof root.model[i] === "string" ? root.model[i] : (root.model[i].text || "")
                                if (t.length > widest.length)
                                    widest = t
                            }
                            return widest
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theming.radiusLg
                        color: root.effTone ? root.effTone.surfaceCont : Theming.surfaceContainer
                    }

                    Column {
                        id: menuContent

                        anchors.fill: parent
                        anchors.margins: Theming.spacingSm
                        spacing: 0

                        Repeater {
                            model: root.model

                            delegate: Rectangle {
                                id: menuItem

                                required property var modelData
                                required property int index

                                readonly property bool isSelected: index === root.currentIndex
                                readonly property bool isFirst: index === 0
                                readonly property bool isLast: index === root.model.length - 1
                                readonly property string itemText: typeof modelData === "string" ? modelData : (modelData.text || "")
                                readonly property string itemIcon: typeof modelData === "object" && modelData.icon ? modelData.icon : ""

                                width: menuContent.width
                                height: root.buttonHeight
                                radius: isSelected ? Theming.radius : Theming.radiusSm
                                topLeftRadius: isFirst ? Theming.radiusMd : radius
                                topRightRadius: isFirst ? Theming.radiusMd : radius
                                bottomLeftRadius: isLast ? Theming.radiusMd : radius
                                bottomRightRadius: isLast ? Theming.radiusMd : radius
                                color: isSelected ? (root.effTone ? root.effTone.acc : Theming.secondaryContainer) : itemMouse.containsMouse ? Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover) : "transparent"

                                Behavior on color {
                                    MatusColorAnim {
                                        type: MatusAnim.FastEffects
                                    }
                                }

                                Behavior on radius {
                                    MatusAnim {
                                        type: MatusAnim.EmphasizedSmall
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theming.spacingMd
                                    anchors.rightMargin: Theming.spacingMd
                                    spacing: Theming.spacingSm

                                    MatusIcon {
                                        visible: menuItem.isSelected
                                        text: menuItem.isSelected ? "check" : ""
                                        color: root.effTone ? root.effTone.accOn : Theming.secondaryContainerOn
                                        font.pixelSize: root.iconSize
                                        fill: 1.0
                                    }

                                    MatusIcon {
                                        visible: text !== ""
                                        text: menuItem.itemIcon
                                        color: menuItem.isSelected ? (root.effTone ? root.effTone.accOn : Theming.secondaryContainerOn) : Theming.surfaceVariantOn
                                        font.pixelSize: root.iconSize
                                        fill: root.iconFill
                                    }

                                    MatusText {
                                        text: menuItem.itemText
                                        color: menuItem.isSelected ? (root.effTone ? root.effTone.accOn : Theming.secondaryContainerOn) : Theming.surfaceOn
                                        size: root.fontSize
                                        weight: MatusText.Weight.Medium
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: itemMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.soundEnabled)
                                            MatusSoundService.playUi("ui-click")
                                        root.selected(menuItem.index)
                                        root.expanded = false
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

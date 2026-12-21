import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property string iconActiveName: ""
    property bool active: false
    property bool showIcon: iconName !== ""
    property bool showIconCircle: true
    property bool iconClickable: false
    property int iconShape: MaterialShape.Shape.Cookie4Sided
    property var tone: null
    property color activeIconBgColor: root.effTone ? (root.effTone.bg ?? root.effTone.acc) : Theming.primaryContainer
    property color activeIconTextColor: root.effTone ? (root.effTone.on ?? root.effTone.accOn) : Theming.primaryContainerOn
    property color inactiveIconBgColor: Theming.surfaceContainerHighest
    property color inactiveIconTextColor: Theming.surfaceVariantOn
    property bool stackRightOverride: false
    default property alias middleChildren: middleSlot.data
    property alias rightChildren: rightSlot.data

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property bool _compact: QsWindow.window?.compactRows ?? false
    property bool _hasConnectedButton: false
    readonly property bool stackRight: root.stackRightOverride || (root._compact && root._hasConnectedButton)
    readonly property real _vPad: root.stackRight ? Math.round(10 * Theming.paddingMultiplier) : 0
    readonly property real stackedHeight: headerRow.implicitHeight + mainCol.spacing + rightSlot.implicitHeight + root._vPad * 2

    signal iconClicked

    function _syncRightPlacement() {
        let found = false
        for (let i = 0; i < rightSlot.children.length; i++) {
            const c = rightSlot.children[i]
            if (c && c.objectName === "matusConnectedButton") {
                found = true
                break
            }
        }
        root._hasConnectedButton = found
        const stacked = root.stackRight
        rightSlot.parent = stacked ? mainCol : headerRow
        rightSlot.Layout.fillWidth = stacked
        for (let i = 0; i < rightSlot.children.length; i++) {
            const c = rightSlot.children[i]
            if (c && c.objectName === "matusConnectedButton") {
                c.fillWidth = stacked
                c.Layout.fillWidth = stacked
            }
        }
    }

    anchors.fill: parent

    Component.onCompleted: root._syncRightPlacement()
    onStackRightChanged: root._syncRightPlacement()

    ColumnLayout {
        id: mainCol

        anchors.fill: parent
        anchors.leftMargin: Theming.spacingLg
        anchors.rightMargin: Theming.spacingLg
        anchors.topMargin: root._vPad
        anchors.bottomMargin: root._vPad
        spacing: Math.round(8 * Theming.spacingMultiplier)

        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            Layout.fillHeight: !root.stackRight
            spacing: Theming.spacingMd

            MatusIconButton {
                id: iconCircle

                visible: root.showIcon && root.showIconCircle
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Theming.iconCircleSize
                Layout.preferredHeight: Theming.iconCircleSize

                tone: root.effTone
                morphShape: root.iconShape
                iconName: root.active && root.iconActiveName !== "" ? root.iconActiveName : root.iconName
                active: root.active
                iconFill: root.active ? 1.0 : 0.0
                bgColor: root.active ? root.activeIconBgColor : root.inactiveIconBgColor
                iconColor: root.active ? root.activeIconTextColor : root.inactiveIconTextColor
                clickable: root.iconClickable
                onClicked: root.iconClicked()
            }

            MatusIcon {
                visible: root.showIcon && !root.showIconCircle
                text: root.active && root.iconActiveName !== "" ? root.iconActiveName : root.iconName
                fill: root.active ? 1.0 : 0.0
                color: root.active ? (root.effTone ? root.effTone.acc : Theming.primary) : root.inactiveIconTextColor
                font.pixelSize: Theming.iconSizeSm
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                id: middleCol

                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: implicitHeight
                Layout.alignment: Qt.AlignVCenter
                spacing: (titleText.visible || subtitleText.visible) ? 2 : 0

                MatusText {
                    id: titleText

                    visible: root.title !== ""
                    text: root.title
                    color: root.effTone ? root.effTone.on : Theming.surfaceOn
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                MatusText {
                    id: subtitleText

                    visible: root.subtitle !== "" && (!root._compact || root.stackRight)
                    text: root.subtitle
                    color: root.effTone ? Theming.withAlpha(root.effTone.on, Theming.opacityHint) : Theming.withAlpha(Theming.surfaceVariantOn, Theming.opacityHint)
                    size: Theming.fontSizeSmallie
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                ColumnLayout {
                    id: middleSlot

                    visible: middleSlot.children.length > 0
                    Layout.fillWidth: true
                    spacing: 0
                }
            }

            RowLayout {
                id: rightSlot

                Layout.alignment: Qt.AlignVCenter
                spacing: Theming.spacingSm
                onChildrenChanged: root._syncRightPlacement()
            }
        }
    }
}

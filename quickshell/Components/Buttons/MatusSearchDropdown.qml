pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Inputs
import qs.Components.Visual

// Searchable dropdown with animated flyout search menu.
Item {
    id: root

    property var entries: [] // [{label, value}] — value defaults to label when omitted
    property var selectedValue: null
    property string promptText: "Select"
    property bool expanded: false
    property bool enabled: true
    property real customWidth: 0
    property real buttonHeight: Theming.rowHeightSlim
    property real menuWidth: 0
    property int listHeight: Math.round(240 * Theming.paddingMultiplier)
    property int maxResults: 60
    property string placeholderText: "Search..."
    property real iconFill: 1.0
    property bool nudgeOnHover: true
    property real hoverScale: 1.02
    property real pressScale: 0.97
    property real nudgeY: Math.round(-1.5 * Theming.paddingMultiplier)

    readonly property bool hovered: button.hovered
    readonly property bool isEngaged: button.isEngaged
    readonly property var currentEntry: entries.find(e => (e.value ?? e.label) === selectedValue) ?? null
    readonly property string currentText: currentEntry ? currentEntry.label : promptText

    signal entrySelected(var entry)

    implicitHeight: buttonHeight
    implicitWidth: button.implicitWidth
    width: customWidth > 0 ? customWidth : implicitWidth

    onVisibleChanged: if (!visible && expanded)
        expanded = false
    onEnabledChanged: if (!enabled && expanded)
        expanded = false

    // Pill trigger
    Rectangle {
        id: button

        readonly property bool hovered: root.enabled && buttonArea.containsMouse
        readonly property bool pressed: root.enabled && buttonArea.containsPress
        readonly property bool isEngaged: root.enabled && (buttonArea.containsMouse || root.expanded)
        readonly property real cornerRadius: button.pressed ? Math.round(8 * Theming.radiusMultiplier) : (root.expanded ? Theming.radiusMd : height / 2)

        anchors.left: root.customWidth > 0 ? parent.left : undefined
        anchors.right: root.customWidth > 0 ? parent.right : undefined
        anchors.centerIn: root.customWidth > 0 ? undefined : parent
        height: root.buttonHeight
        implicitWidth: buttonRow.implicitWidth + Theming.spacingLg * 2
        radius: cornerRadius
        color: Theming.primaryContainer
        scale: (root.nudgeOnHover && root.enabled) ? (button.pressed ? root.pressScale : (button.isEngaged ? root.hoverScale : 1.0)) : 1.0
        transformOrigin: Item.Center

        transform: Translate {
            y: (root.nudgeOnHover && root.enabled) ? (button.pressed ? Math.round(1 * Theming.paddingMultiplier) : (button.isEngaged ? root.nudgeY : 0)) : 0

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

        Behavior on radius {
            MatusAnim {
                type: MatusAnim.EmphasizedSmall
            }
        }

        // M3 state layer — hover/press scrim over the pill
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theming.withAlpha(Theming.surfaceOn, button.pressed ? Theming.opacityPress : button.isEngaged ? Theming.opacityHover : 0)

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MatusRipple {
            id: ripple

            anchors.fill: parent
            cornerRadius: button.radius
            rippleColor: Theming.withAlpha(Theming.primaryContainerOn, 0.16)
        }

        RowLayout {
            id: buttonRow

            anchors.fill: parent
            anchors.leftMargin: Theming.spacingLg
            anchors.rightMargin: Theming.spacingLg
            spacing: Theming.spacingSm

            MatusText {
                text: root.currentText
                color: Theming.primaryContainerOn
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.Medium
                Layout.fillWidth: true
                elide: Text.ElideRight

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MatusIcon {
                text: "keyboard_arrow_down"
                color: Theming.withAlpha(Theming.primaryContainerOn, Theming.opacitySecondary)
                font.pixelSize: Theming.iconSizeMd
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
        }

        MouseArea {
            id: buttonArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: root.enabled
            onPressed: mouse => ripple.triggerRipple(mouse.x, mouse.y)
            onClicked: root.expanded = !root.expanded
        }
    }

    // Flyout card (Loader-gated so QsWindow.contentItem isn't read during window-less construction)
    Loader {
        active: root.expanded
        visible: active

        sourceComponent: Component {
            Item {
                id: menuLayer

                parent: button.QsWindow.contentItem
                anchors.fill: parent
                z: 9999

                // Track item-chain geometry so the card follows scroll, reflow, and resize.
                TransformWatcher {
                    id: watcher

                    a: button.QsWindow.contentItem
                    b: button
                }

                // Full-screen dismiss handler
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: root.expanded = false
                }

                // Card
                Item {
                    id: menuCard

                    // Matches the trigger's scaled visual width so menu and button align pixel-perfect
                    readonly property real targetButtonScale: (root.nudgeOnHover && root.enabled) ? root.hoverScale : 1.0
                    readonly property real scaledButtonWidth: Math.round(button.width * targetButtonScale)
                    readonly property real effectiveWidth: root.menuWidth > 0 ? root.menuWidth : Math.max(scaledButtonWidth, Math.round(280 * Theming.paddingMultiplier))

                    // Auto-flips above when the card would overflow the window bottom
                    readonly property bool opensUp: {
                        const currentTransform = watcher.transform
                        // force binding re-eval on transform change
                        var ci = button.QsWindow.contentItem
                        if (!ci)
                            return false
                        return button.mapToItem(ci, 0, button.height).y + Theming.spacingSm + height > ci.height
                    }

                    focus: true
                    Keys.onEscapePressed: function (event) {
                        root.expanded = false
                        event.accepted = true
                    }

                    x: {
                        const currentTransform = watcher.transform
                        // force binding re-eval on transform change
                        var ci = button.QsWindow.contentItem
                        if (!ci)
                            return 0

                        var pos = button.mapToItem(ci, 0, 0)
                        return Math.max(Theming.spacingSm, Math.min(pos.x, ci.width - width - Theming.spacingSm))
                    }
                    y: {
                        const currentTransform = watcher.transform
                        // force binding re-eval on transform change
                        var ci = button.QsWindow.contentItem
                        if (!ci)
                            return 0

                        if (menuCard.opensUp)
                            return button.mapToItem(ci, 0, 0).y - height - Theming.spacingSm
                        return button.mapToItem(ci, 0, button.height).y + Theming.spacingSm
                    }
                    width: menuCard.effectiveWidth
                    height: searchList.implicitHeight + Theming.spacingMd * 2
                    opacity: 0

                    Component.onCompleted: {
                        menuCard.opacity = 1
                        menuScale.yScale = 1
                        searchList.forceActiveFocus()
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

                    // Intercept clicks on card padding so they do not dismiss the menu
                    MouseArea {
                        anchors.fill: parent
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theming.radiusLg
                        color: Theming.surfaceContainer

                        MatusShellShadow {}
                    }

                    MatusSearchList {
                        id: searchList

                        anchors.fill: parent
                        anchors.margins: Theming.spacingMd
                        entries: root.entries
                        selectedValue: root.selectedValue
                        listHeight: root.listHeight
                        maxResults: root.maxResults
                        placeholderText: root.placeholderText

                        onEntrySelected: entry => {
                            root.entrySelected(entry)
                            root.expanded = false
                        }
                    }
                }
            }
        }
    }
}

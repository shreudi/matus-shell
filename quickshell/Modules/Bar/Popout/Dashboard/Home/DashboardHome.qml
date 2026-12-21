pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations

RowLayout {
    id: root

    property bool isOpen: false
    property bool island: false
    property real hoverScale: 1.010
    property real pressScale: 0.98
    property real nudgeY: Math.round(-1 * Theming.paddingMultiplier)
    readonly property int narrowCardWidth: Math.round(160 * Theming.paddingMultiplier)
    readonly property int wideCardMinWidth: Math.round(300 * Theming.paddingMultiplier)
    readonly property int quickActionsWidth: Math.round(58 * Theming.paddingMultiplier)
    readonly property int topRowHeight: Math.round(160 * Theming.paddingMultiplier)
    readonly property int bottomRowHeight: Math.round(160 * Theming.paddingMultiplier)

    signal clockClicked
    signal weatherClicked
    signal musicClicked
    signal calendarClicked
    signal controlCenterClicked
    signal batteryClicked
    signal notificationsClicked
    signal notesClicked

    function _nav(action): void {
        MatusSoundService.playUi(MatusSoundService.keys.uiNav)
        action()
    }

    implicitWidth: 3 * Theming.spacingMd + wideCardMinWidth + narrowCardWidth + calendar.implicitWidth + Theming.panelPadding * 2 + quickActionsWidth
    implicitHeight: topRowHeight + Theming.spacingMd + bottomRowHeight
    spacing: Theming.spacingMd

    // Two-row card grid: clock/profile and visualiser/weather
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Theming.spacingMd

        // Top row: clock card (wide) + profile card (narrow)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.topRowHeight
            spacing: Theming.spacingMd

            Rectangle {
                id: clockCard

                readonly property bool isHovered: clockMa.containsMouse && !clockMa.containsPress
                readonly property bool isPressed: clockMa.containsPress

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: root.wideCardMinWidth
                radius: Theming.radiusLg
                color: Theming.primaryContainer
                z: (isHovered || isPressed) ? 2 : 0
                scale: isPressed ? root.pressScale : (isHovered ? root.hoverScale : 1.0)
                transformOrigin: Item.Center

                transform: Translate {
                    y: clockCard.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (clockCard.isHovered ? root.nudgeY : 0)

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

                // Clock hero content
                HomeClock {
                    isOpen: root.isOpen

                    anchors.fill: parent
                }

                MouseArea {
                    id: clockMa

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._nav(root.clockClicked)
                }
            }

            Rectangle {
                id: profileCard

                readonly property bool isHovered: profileHover.hovered && !isPressed
                readonly property bool isPressed: profileMa.containsPress

                Layout.preferredWidth: root.narrowCardWidth
                Layout.fillHeight: true
                radius: Theming.radiusLg
                color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
                z: (isHovered || isPressed) ? 2 : 0
                scale: isPressed ? root.pressScale : (isHovered ? root.hoverScale : 1.0)
                transformOrigin: Item.Center

                transform: Translate {
                    y: profileCard.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (profileCard.isHovered ? root.nudgeY : 0)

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

                HoverHandler {
                    id: profileHover
                }

                // Profile avatar content
                HomeProfile {
                    id: profile

                    isOpen: root.isOpen

                    anchors.fill: parent
                    anchors.margins: Theming.panelPadding
                }

                MouseArea {
                    id: profileMa

                    anchors.fill: parent
                    z: -1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._nav(MatusFaceService.pickImage)
                }
            }
        }

        // Bottom row: audio visualiser (narrow) + weather card (wide)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.bottomRowHeight
            spacing: Theming.spacingMd

            Rectangle {
                id: visualiserCard

                readonly property bool isHovered: visualiserMa.containsMouse && !visualiserMa.containsPress
                readonly property bool isPressed: visualiserMa.containsPress

                Layout.preferredWidth: root.narrowCardWidth
                Layout.fillHeight: true
                radius: Theming.radiusLg
                color: Theming.primaryContainer
                z: (isHovered || isPressed) ? 2 : 0
                scale: isPressed ? root.pressScale : (isHovered ? root.hoverScale : 1.0)
                transformOrigin: Item.Center

                transform: Translate {
                    y: visualiserCard.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (visualiserCard.isHovered ? root.nudgeY : 0)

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

                // Cassette reel visualiser with radial audio halo
                HomeVisualiser {
                    isOpen: root.isOpen

                    anchors.fill: parent
                }

                MouseArea {
                    id: visualiserMa

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._nav(root.musicClicked)
                }
            }

            Rectangle {
                id: weatherCard

                readonly property bool isHovered: weatherMa.containsMouse && !weatherMa.containsPress
                readonly property bool isPressed: weatherMa.containsPress

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: root.wideCardMinWidth
                radius: Theming.radiusLg
                color: Theming.primaryContainer
                z: (isHovered || isPressed) ? 2 : 0
                scale: isPressed ? root.pressScale : (isHovered ? root.hoverScale : 1.0)
                transformOrigin: Item.Center

                transform: Translate {
                    y: weatherCard.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (weatherCard.isHovered ? root.nudgeY : 0)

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

                // Weather hero content
                HomeWeather {
                    isOpen: root.isOpen

                    anchors.fill: parent
                }

                MouseArea {
                    id: weatherMa

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._nav(root.weatherClicked)
                }
            }
        }
    }

    // Control center and quick actions column
    ColumnLayout {
        Layout.preferredWidth: root.quickActionsWidth
        Layout.fillHeight: true
        spacing: Theming.spacingSm

        HomeControlCenter {
            isOpen: root.isOpen

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(146 * Theming.paddingMultiplier)

            onClicked: root._nav(root.controlCenterClicked)
        }

        HomeQuickActions {
            isOpen: root.isOpen

            Layout.fillWidth: true
            Layout.fillHeight: true

            onBatteryClicked: root._nav(root.batteryClicked)
            onNotificationsClicked: root._nav(root.notificationsClicked)
            onNotesClicked: root._nav(root.notesClicked)
        }
    }

    // Calendar column
    Rectangle {
        id: calendarCard

        readonly property bool isHovered: calendarHover.hovered && !isPressed
        readonly property bool isPressed: calendarMa.containsPress

        Layout.preferredWidth: calendar.implicitWidth + Theming.panelPadding * 2
        Layout.fillHeight: true
        radius: Theming.radiusLg
        color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)
        z: (isHovered || isPressed) ? 2 : 0
        scale: isPressed ? root.pressScale : (isHovered ? root.hoverScale : 1.0)
        transformOrigin: Item.Center

        transform: Translate {
            y: calendarCard.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (calendarCard.isHovered ? root.nudgeY : 0)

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

        HoverHandler {
            id: calendarHover
        }

        // Month calendar content
        HomeCalendar {
            id: calendar

            isOpen: root.isOpen

            anchors.fill: parent
            anchors.margins: Theming.panelPadding

            onDayClicked: function (day) {
                root._nav(root.calendarClicked)
            }
        }

        MouseArea {
            id: calendarMa

            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onClicked: root._nav(root.calendarClicked)
        }
    }
}

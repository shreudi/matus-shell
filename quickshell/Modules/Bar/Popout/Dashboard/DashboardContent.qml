pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar.Popout.Dashboard.Battery
import qs.Modules.Bar.Popout.Dashboard.Clock
import qs.Modules.Bar.Popout.Dashboard.Components
import qs.Modules.Bar.Popout.Dashboard.ControlCenter as DashboardControlCenterModule
import qs.Modules.Bar.Popout.Dashboard.Home
import qs.Modules.Bar.Popout.Dashboard.Music
import qs.Modules.Bar.Popout.Dashboard.Notes
import qs.Modules.Bar.Popout.Dashboard.Notifications
import qs.Modules.Bar.Popout.Dashboard.Weather

RowLayout {
    id: root

    property bool isOpen: false
    property var bar: null
    property real maxHeight: 0
    property bool showNav: true
    property bool island: false
    readonly property real effectiveMaxHeight: root.maxHeight > 0 ? root.maxHeight : (!root.bar || !root.bar.screen ? 600 : Math.max(300, root.bar.screen.height - root._popupMaxMargin))
    property int activeIndex: 0
    property var backStack: [0]
    readonly property bool canGoBack: root.backStack.length > 1
    readonly property var viewNames: ["home", "weather", "music", "clock", "notes", "notifications", "battery", "controlcenter"]
    readonly property string activeViewName: viewNames[activeIndex] ?? "home"
    readonly property var views: [homeView, weatherLoader, musicLoader, clockLoader, notesLoader, notificationsLoader, batteryLoader, controlCenterLoader]
    readonly property Item activeView: views[activeIndex].item ?? views[activeIndex]
    readonly property int _popupMaxMargin: 80
    readonly property real _maxViewHeight: root.effectiveMaxHeight - Theming.panelPadding * 2

    // Bubble-up from views so the popout host can close
    signal focusRequested
    signal dispatchAfterCloseRequested(var actionFn)

    function viewIndex(view) {
        if (typeof view === "number")
            return view
        const idx = root.viewNames.indexOf(view)
        return idx >= 0 ? idx : 0
    }

    function selectView(index) {
        if (index === activeIndex)
            return
        root.backStack = root.backStack.concat([index])
        activeIndex = index
        if (index > 0)
            views[index].active = true
    }

    function goBack() {
        if (!root.canGoBack)
            return
        const next = root.backStack[root.backStack.length - 2]
        root.backStack = root.backStack.slice(0, -1)
        activeIndex = next
        if (next > 0)
            views[next].active = true
    }

    // Reset to home view when the popout closes without destroying warm instances
    function closeSession() {
        root.backStack = [0]
        activeIndex = 0
        if (controlCenterLoader.item)
            controlCenterLoader.item.resetSession()
    }

    spacing: Theming.spacingMd

    // Active view slot; frosted during view crossfades
    FrostMorph {
        id: viewArea

        progress: Math.max(homeView.opacity, weatherLoader.opacity, musicLoader.opacity, clockLoader.opacity, notesLoader.opacity, notificationsLoader.opacity, batteryLoader.opacity, controlCenterLoader.opacity)
        blurMax: 6

        implicitWidth: root.activeView ? root.activeView.implicitWidth : 0
        implicitHeight: root.activeView ? root.activeView.implicitHeight : 0

        DashboardHome {
            id: homeView

            isOpen: root.isOpen && root.activeIndex === 0
            island: root.island
            width: implicitWidth
            height: implicitHeight
            opacity: root.activeIndex === 0 ? 1 : 0
            visible: opacity > 0.01

            onClockClicked: root.selectView(root.viewIndex("clock"))
            onWeatherClicked: root.selectView(root.viewIndex("weather"))
            onMusicClicked: root.selectView(root.viewIndex("music"))
            onCalendarClicked: root.selectView(root.viewIndex("clock"))
            onControlCenterClicked: root.selectView(root.viewIndex("controlcenter"))
            onBatteryClicked: root.selectView(root.viewIndex("battery"))
            onNotificationsClicked: root.selectView(root.viewIndex("notifications"))
            onNotesClicked: root.selectView(root.viewIndex("notes"))

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: weatherLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 1 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardWeather {
                isOpen: root.isOpen && root.activeIndex === 1
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: musicLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 2 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardMusic {
                isOpen: root.isOpen && root.activeIndex === 2
                onFocusRequested: root.focusRequested()
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: clockLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 3 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardClock {
                isOpen: root.isOpen && root.activeIndex === 3
                bar: root.bar
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: notesLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 4 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardNotes {
                isOpen: root.isOpen && root.activeIndex === 4
                bar: root.bar
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: notificationsLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 5 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardNotifications {
                isOpen: root.isOpen && root.activeIndex === 5
                bar: root.bar
                onFocusRequested: root.focusRequested()
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: batteryLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 6 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardBattery {
                isOpen: root.isOpen && root.activeIndex === 6
                bar: root.bar
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }

        Loader {
            id: controlCenterLoader

            active: false
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            opacity: root.activeIndex === 7 ? 1 : 0
            visible: opacity > 0.01

            sourceComponent: DashboardControlCenterModule.DashboardControlCenter {
                isOpen: root.isOpen && root.activeIndex === 7
                bar: root.bar
                maxHeight: root._maxViewHeight
                onCloseRequested: root.focusRequested()
                onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
            }

            Behavior on opacity {
                enabled: root.isOpen || root.visible

                ViewFade {}
            }
        }
    }

    // Rail column; back button sits on top of the nav (hidden with the rail)
    ColumnLayout {
        visible: root.showNav
        Layout.alignment: Qt.AlignVCenter
        spacing: Theming.spacingSm

        Item {
            id: backButton

            readonly property bool isHovered: backMa.containsMouse

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(44 * Theming.paddingMultiplier)
            implicitHeight: Math.round(44 * Theming.paddingMultiplier)
            opacity: root.canGoBack ? 1 : 0.4

            MaterialShape {
                anchors.fill: parent
                shape: backButton.isHovered && root.canGoBack ? MaterialShape.Shape.Cookie6Sided : MaterialShape.Shape.Pill
                color: Theming.primaryContainer
                scale: backButton.isHovered && root.canGoBack ? 1.06 : 1.0

                Behavior on scale {
                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "arrow_back"
                color: Theming.primaryContainerOn
                font.pixelSize: Theming.iconSizeLg
            }

            MatusRipple {
                anchors.fill: parent
                cornerRadius: parent.width / 2
            }

            MouseArea {
                id: backMa

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.goBack()
            }
        }

        // Vertical navigation rail on the right
        DashboardNav {
            activeIndex: root.activeIndex
            onNavigate: index => root.selectView(index)
        }
    }

    // Dashboard view crossfade
    component ViewFade: MatusAnim {
        type: MatusAnim.DefaultEffects
    }
}

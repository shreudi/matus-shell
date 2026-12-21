pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Overlays
import qs.Modules.Bar
import qs.Modules.Hub
import qs.Modules.Notifications
import qs.Modules.Bar.Modal
import qs.Modules.Bar.Sidebar as BarSidebar
import qs.Modules.Bar.Popout.ActiveWindow
import qs.Modules.Bar.Popout.Dashboard
import qs.Modules.Bar.Popout.MediaPlayer
import qs.Modules.Bar.Popout.PowerProfile
import qs.Modules.Bar.Popout.SystemMonitor
import qs.Modules.Bar.Popout.SystemTray as SystemTray
import qs.Modules.Bar.Popout.Taskbar as TaskbarPopout

Item {
    id: root

    required property var bar
    readonly property bool _isDynamicIslandNotifs: root.bar && root.bar.geometry.isDynamicIslandActive && MatusConfig.bar.island.notificationsPopup
    readonly property var _overlayDescriptors: [
        {
            "key": "sidebar",
            "component": sidebarComp,
            "warm": true
        },
        {
            "key": "powerProfile",
            "component": powerProfileComp,
            "warm": false
        },
        {
            "key": "mediaPlayer",
            "component": mediaPlayerComp,
            "warm": false
        },
        {
            "key": "dashboard",
            "component": dashboardComp,
            "warm": true
        },
        {
            "key": "systemMonitor",
            "component": systemMonitorComp,
            "warm": false
        },
        {
            "key": "activeWindow",
            "component": activeWindowComp,
            "warm": false
        },
        {
            "key": "systemTray",
            "component": systemTrayComp,
            "warm": false
        },
        {
            "key": "taskbarPreview",
            "component": taskbarPreviewComp,
            "warm": false
        }
    ]

    // Fill parent so BarPopout click-outside scrim stays screen-sized.
    anchors.fill: parent

    // Adaptive contrast scrim
    LazyLoader {
        id: adaptiveShadowLoader

        active: root.bar && root.bar.geometry.isTransparent && MatusConfig.bar.adaptiveShadow && !MatusEditMode.presented

        AdaptiveShadow {
            bar: root.bar
        }
    }

    // Persistent notification toast surface; suppressed when island renders its own popups.
    Notifications {
        bar: root.bar
        suppressed: root._isDynamicIslandNotifs || MatusEditMode.presented
    }

    // Item-hosted overlays instantiated from the descriptor table
    Repeater {
        model: root._overlayDescriptors

        delegate: OverlaySlot {}
    }

    // Window-hosted overlays require LazyLoader rather than item-parented Loader
    LazyLoader {
        id: powerMenuLoader

        active: false
        Component.onCompleted: MatusOverlays.registerOverlay("powerMenu", powerMenuLoader, false)
        Component.onDestruction: MatusOverlays.unregisterOverlay("powerMenu")

        PowerMenu {
            bar: root.bar
            onCloseFinished: powerMenuLoader.active = false
        }
    }

    LazyLoader {
        id: hubLoader

        active: false
        Component.onCompleted: MatusOverlays.registerOverlay("hub", hubLoader, false)
        Component.onDestruction: MatusOverlays.unregisterOverlay("hub")

        Hub {
            onCloseFinished: hubLoader.active = false
        }
    }

    // Unpin confirmation modal for taskbar widget
    MatusConfirmPopup {
        id: taskbarUnpinPopup

        property string _pendingAppId: ""

        bar: root.bar
        confirmColor: Theming.error
        confirmTextColor: Theming.errorOn
        onConfirmed: {
            if (_pendingAppId !== "")
                MatusTaskbarService.togglePin(_pendingAppId)
            _pendingAppId = ""
        }
        onCancelled: _pendingAppId = ""
    }

    Connections {
        function onConfirmUnpinTaskbarApp(appId) {
            taskbarUnpinPopup._pendingAppId = appId
            taskbarUnpinPopup.show("Unpin App", "", "Are you sure you want to remove this app from the taskbar?", "Unpin")
        }

        target: MatusOverlays
    }

    Component {
        id: sidebarComp

        BarSidebar.Sidebar {
            bar: root.bar
            hubToggleFn: () => MatusOverlays.requestOverlay("hub")
            // Destroy-on-close loader, so active tracks the Hub's open state.
            settingsOpen: hubLoader.active
        }
    }

    Component {
        id: powerProfileComp

        PowerProfile {
            bar: root.bar
        }
    }

    Component {
        id: mediaPlayerComp

        MediaPlayer {
            bar: root.bar
        }
    }

    Component {
        id: dashboardComp

        Dashboard {
            bar: root.bar
        }
    }

    Component {
        id: systemMonitorComp

        SystemMonitor {
            bar: root.bar
        }
    }

    Component {
        id: activeWindowComp

        ActiveWindow {
            bar: root.bar
        }
    }

    Component {
        id: systemTrayComp

        SystemTray.SystemTrayPopup {
            bar: root.bar
        }
    }

    Component {
        id: taskbarPreviewComp

        TaskbarPopout.TaskbarPreviewPopup {
            bar: root.bar
        }
    }

    component OverlaySlot: Loader {
        id: slot

        required property var modelData

        active: false
        anchors.fill: parent
        asynchronous: true
        sourceComponent: slot.modelData.component
        Component.onCompleted: MatusOverlays.registerOverlay(slot.modelData.key, slot, slot.modelData.warm)
        Component.onDestruction: MatusOverlays.unregisterOverlay(slot.modelData.key)
        onLoaded: {
            if (!slot.modelData.warm && slot.item && slot.item.closeFinished)
                slot.item.closeFinished.connect(() => {
                    slot.active = false
                })
            MatusOverlays.notifyLoaded(slot.modelData.key)
        }
    }
}

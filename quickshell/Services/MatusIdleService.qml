pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Services

Item {
    id: root

    property bool idleInhibited: MatusState.idleInhibited
    property bool screenIsOff: false // tracks dpms-off so wakeMonitor only runs when needed

    readonly property bool _lockEnabled: MatusConfig.services.idle.lockEnabled
    readonly property int _lockTimeout: MatusConfig.services.idle.lockTimeout
    readonly property bool _screenOffEnabled: MatusConfig.services.idle.screenOffEnabled
    readonly property int _screenOffTimeout: MatusConfig.services.idle.screenOffTimeout
    readonly property bool _suspendEnabled: MatusConfig.services.idle.suspendEnabled
    readonly property int _suspendTimeout: MatusConfig.services.idle.suspendTimeout

    signal lockRequested
    signal sleepRequested

    function toggle() {
        MatusState.idleInhibited = !MatusState.idleInhibited
        MatusLogger.log("Idle", root.idleInhibited ? "Idle inhibitor enabled" : "Idle inhibitor disabled")
    }

    function restartMonitors() {
        if (monitorLoader.active) {
            monitorLoader.active = false
            reloadMonitorsTimer.start()
        } else if (MatusConfig.configLoaded) {
            reloadMonitorsTimer.start()
        }
    }

    on_LockEnabledChanged: restartMonitors()
    on_LockTimeoutChanged: restartMonitors()
    on_ScreenOffEnabledChanged: restartMonitors()
    on_ScreenOffTimeoutChanged: restartMonitors()
    on_SuspendEnabledChanged: restartMonitors()
    on_SuspendTimeoutChanged: restartMonitors()

    onIdleInhibitedChanged: {
        MatusLogger.log("Idle", "Inhibitor changed, monitors will " + (root.idleInhibited ? "pause" : "resume"))
    }

    Component.onCompleted: {
        if (MatusConfig.configLoaded) {
            MatusLogger.log("Idle", "Service initialized (inhibited: " + root.idleInhibited + ", lock: " + (_lockEnabled ? _lockTimeout + "s" : "disabled") + ", screenOff: " + (_screenOffEnabled ? _screenOffTimeout + "s" : "disabled") + ", suspend: " + (_suspendEnabled ? _suspendTimeout + "s" : "disabled") + ")")
        }
    }

    Connections {
        function onConfigLoadedChanged() {
            if (MatusConfig.configLoaded) {
                MatusLogger.log("Idle", "Service initialized (inhibited: " + root.idleInhibited + ", lock: " + (_lockEnabled ? _lockTimeout + "s" : "disabled") + ", screenOff: " + (_screenOffEnabled ? _screenOffTimeout + "s" : "disabled") + ", suspend: " + (_suspendEnabled ? _suspendTimeout + "s" : "disabled") + ")")
            }
        }

        target: MatusConfig
    }

    Timer {
        id: dpmsOffTimer

        interval: 350
        repeat: false
        onTriggered: {
            MatusLogger.log("Idle", "dpms off")
            Hyprland.dispatch("hl.dsp.dpms({ action = 'off' })")
            root.screenIsOff = true
        }
    }

    Timer {
        id: suspendDelayTimer

        // Wait until the WlSessionLock has actually established before cutting power;
        // lock() engages it 260ms after the request, plus workspace transition time.
        property int lockWaits: 0

        interval: 350
        repeat: false
        onTriggered: {
            if (!MatusLockService.locked && lockWaits < 3) {
                lockWaits++
                suspendDelayTimer.start()
                return
            }
            lockWaits = 0
            MatusDaemonService.send("session_action", {
                "sessionAction": "suspend"
            })
        }
    }

    Timer {
        id: reloadMonitorsTimer

        interval: 50
        repeat: false
        onTriggered: monitorLoader.active = true
    }

    Loader {
        id: monitorLoader

        active: MatusConfig.configLoaded
        sourceComponent: Item {
            IdleMonitor {
                id: lockMonitor

                timeout: root._lockTimeout
                respectInhibitors: true
                enabled: root._lockEnabled && root._lockTimeout > 0 && !root.idleInhibited
                onIsIdleChanged: {
                    if (isIdle) {
                        MatusLogger.log("Idle", "Lock timeout reached, locking")
                        root.lockRequested()
                    }
                }
            }

            IdleMonitor {
                id: screenOffMonitor

                timeout: root._screenOffTimeout
                respectInhibitors: true
                enabled: root._screenOffEnabled && root._screenOffTimeout > 0 && !root.idleInhibited
                onIsIdleChanged: {
                    if (isIdle) {
                        if (MatusConfig.services.idle.lockBeforeSleep) {
                            MatusLogger.log("Idle", "Screen off timeout reached, locking before dpms off")
                            root.lockRequested()
                            dpmsOffTimer.start()
                        } else {
                            MatusLogger.log("Idle", "Screen off timeout reached, dpms off")
                            Hyprland.dispatch("hl.dsp.dpms({ action = 'off' })")
                            root.screenIsOff = true
                        }
                    }
                }
            }

            // Only active while screen is off so lock-surface artificial wake doesn't desync screenOffMonitor.
            IdleMonitor {
                id: wakeMonitor

                timeout: 100
                respectInhibitors: false
                enabled: root.screenIsOff
                onIsIdleChanged: {
                    if (!isIdle) {
                        MatusLogger.log("Idle", "User activity detected, dpms on")
                        Hyprland.dispatch("hl.dsp.dpms({ action = 'on' })")
                        root.screenIsOff = false
                    }
                }
            }

            IdleMonitor {
                id: suspendMonitor

                timeout: root._suspendTimeout
                respectInhibitors: true
                enabled: root._suspendEnabled && root._suspendTimeout > 0 && !root.idleInhibited
                onIsIdleChanged: {
                    if (isIdle) {
                        MatusLogger.log("Idle", "Suspend timeout reached, suspending")
                        root.sleepRequested()
                        if (MatusConfig.services.idle.lockBeforeSleep) {
                            root.lockRequested()
                            suspendDelayTimer.start()
                        } else {
                            MatusDaemonService.send("session_action", {
                                "sessionAction": "suspend"
                            })
                        }
                    }
                }
            }
        }
    }
}

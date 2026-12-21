pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.Core
import qs.Services

// Session power actions with hold-confirm policy and lock-before-sleep coordination.
Item {
    id: root

    property string _pendingSleepAction: ""

    function needsConfirm(action) {
        return action === "poweroff" || action === "reboot" || action === "logout"
    }

    function actionData(action) {
        switch (action) {
        case "poweroff":
            return {
                "icon": "power_settings_new",
                "label": "Power Off",
                "key": "P"
            }
        case "reboot":
            return {
                "icon": "restart_alt",
                "label": "Reboot",
                "key": "R"
            }
        case "suspend":
            return {
                "icon": "bedtime",
                "label": "Suspend",
                "key": "S"
            }
        case "hibernate":
            return {
                "icon": "mode_standby",
                "label": "Hibernate",
                "key": "H"
            }
        case "lock":
            return {
                "icon": "lock",
                "label": "Lock",
                "key": "L"
            }
        case "logout":
            return {
                "icon": "logout",
                "label": "Log Out",
                "key": "X"
            }
        default:
            return {
                "icon": "help",
                "label": action,
                "key": "?"
            }
        }
    }

    function run(action) {
        switch (action) {
        case "poweroff":
            MatusLogger.log("Ses", "Executing: poweroff")
            MatusDaemonService.send("session_action", {
                "sessionAction": "poweroff"
            })
            break
        case "reboot":
            MatusLogger.log("Ses", "Executing: reboot")
            MatusDaemonService.send("session_action", {
                "sessionAction": "reboot"
            })
            break
        case "suspend":
            MatusLogger.log("Ses", "Executing: suspend")
            MatusIdleService.sleepRequested()
            if (MatusConfig.services.idle.lockBeforeSleep) {
                // Lock directly (no shortcut round-trip) so the WlSessionLock engage time is deterministic.
                MatusOverlays.flushOverlays()
                MatusLockService.lock()
                root._pendingSleepAction = "suspend"
                suspendDelayTimer.start()
            } else {
                MatusDaemonService.send("session_action", {
                    "sessionAction": "suspend"
                })
            }
            break
        case "hibernate":
            MatusLogger.log("Ses", "Executing: hibernate")
            MatusIdleService.sleepRequested()
            if (MatusConfig.services.idle.lockBeforeSleep) {
                // Lock directly (no shortcut round-trip) so the WlSessionLock engage time is deterministic.
                MatusOverlays.flushOverlays()
                MatusLockService.lock()
                root._pendingSleepAction = "hibernate"
                suspendDelayTimer.start()
            } else {
                MatusDaemonService.send("session_action", {
                    "sessionAction": "hibernate"
                })
            }
            break
        case "logout":
            MatusLogger.log("Ses", "Executing: logout")
            Hyprland.dispatch("hl.dsp.exit()")
            break
        case "lock":
            MatusLogger.log("Ses", "Executing: lock")
            Hyprland.dispatch("hl.dsp.global('matushell:lock')")
            break
        }
    }

    // Defer sleep until WlSessionLock establishes (~260ms after workspace switch)
    Timer {
        id: suspendDelayTimer

        property int lockWaits: 0

        interval: 350
        onTriggered: {
            if (root._pendingSleepAction !== "" && !MatusLockService.locked && lockWaits < 3) {
                lockWaits++
                suspendDelayTimer.start()
                return
            }
            lockWaits = 0
            const action = root._pendingSleepAction
            root._pendingSleepAction = ""
            if (action === "suspend")
                MatusDaemonService.send("session_action", {
                    "sessionAction": "suspend"
                })
            else if (action === "hibernate")
                MatusDaemonService.send("session_action", {
                    "sessionAction": "hibernate"
                })
        }
    }
}

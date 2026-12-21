pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Services

// Power profile management service: backed by the Go daemon (matus) via system D-Bus.
Item {
    id: root

    property string activeProfile: "balanced"
    property var availableProfiles: ["balanced"]
    property bool available: false
    property string backend: "none"

    function setProfile(profile) {
        if (!root.available || root.backend === "none")
            return
        if (root.availableProfiles.indexOf(profile) < 0)
            return
        MatusLogger.log("Pow", "Setting profile to " + profile + " (" + root.backend + ")")
        root.activeProfile = profile
        MatusDaemonService.send("set_power_profile", {
            "profile": profile
        })
    }

    function cycleProfile() {
        if (!root.available || !root.availableProfiles || root.availableProfiles.length === 0)
            return
        const currentIdx = root.availableProfiles.indexOf(root.activeProfile)
        const nextIdx = (currentIdx + 1) % root.availableProfiles.length
        root.setProfile(root.availableProfiles[nextIdx])
    }

    Component.onCompleted: {
        MatusDaemonService.subscribe("power", function (data) {
            if (!data)
                return
            root.available = data.available ?? false
            root.backend = data.backend || "none"
            root.activeProfile = data.activeProfile || "balanced"
            root.availableProfiles = data.availableProfiles || [root.activeProfile]
            MatusLogger.log("Pow", "Power state: " + root.activeProfile + " (" + root.backend + ")")
        })
        MatusDaemonService.subscribeConnected(function () {
            MatusDaemonService.send("get_power_profile")
        })
    }
}

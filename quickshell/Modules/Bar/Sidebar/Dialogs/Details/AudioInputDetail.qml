import QtQuick
import Quickshell.Services.Pipewire
import qs.Services
import qs.Modules.Bar.Sidebar.Dialogs.Details.Components

// Wraps AudioDeviceList to display input (microphone) devices
AudioDeviceList {
    logTag: "AudIn"
    title: "Available devices"
    deviceIcon: "mic"
    emptyText: "No input devices found"
    defaultNode: Pipewire.defaultAudioSource
    filterNodes: function (nodes) {
        return nodes.filter(n => {
            return n.audio !== null && !n.isSink && !n.isStream
        })
    }
    setDefault: function (node) {
        MatusAudioService.setDefaultSource(node)
    }
}

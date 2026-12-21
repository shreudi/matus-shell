import QtQuick
import Quickshell.Services.Pipewire
import qs.Services
import qs.Modules.Bar.Sidebar.Dialogs.Details.Components

// Wraps AudioDeviceList to display output (speaker) devices
AudioDeviceList {
    logTag: "AudOut"
    title: "Available devices"
    deviceIcon: "volume_up"
    emptyText: "No output devices found"
    defaultNode: Pipewire.defaultAudioSink
    filterNodes: function (nodes) {
        return nodes.filter(n => {
            return n.audio !== null && n.isSink === true && !n.isStream
        })
    }
    setDefault: function (node) {
        MatusAudioService.setDefaultSink(node)
    }
}

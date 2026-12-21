pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import qs.Core

Item {
    id: root

    property bool hasOutput: false
    property bool hasInput: false
    property int outputVolume: 0
    property bool outputMuted: false
    property int inputVolume: 0
    property bool inputMuted: false
    // Suppresses reactive OSD while CC sliders are interacted with; auto-resets after 500ms.
    property bool osdSuppressed: false

    readonly property string defaultSinkDescription: Pipewire.defaultAudioSink ? (Pipewire.defaultAudioSink.description || Pipewire.defaultAudioSink.name || "") : ""
    readonly property string defaultSourceDescription: Pipewire.defaultAudioSource ? (Pipewire.defaultAudioSource.description || Pipewire.defaultAudioSource.name || "") : ""

    function suppressOsd() {
        root.osdSuppressed = true
        osdSuppressTimer.restart()
    }

    function setOutputVolume(percent) {
        const clamped = Math.max(0, Math.min(100, percent))
        const sink = Pipewire.defaultAudioSink
        if (sink && sink.audio) {
            sink.audio.volume = clamped / 100
            if (sink.audio.muted)
                sink.audio.muted = false
        }
        MatusLogger.log("Aud", "Setting output volume to " + clamped + "%")
    }

    function toggleOutputMute() {
        const sink = Pipewire.defaultAudioSink
        if (sink && sink.audio)
            sink.audio.muted = !sink.audio.muted
        MatusLogger.log("Aud", "Toggling output mute")
    }

    function setInputVolume(percent) {
        const clamped = Math.max(0, Math.min(100, percent))
        const source = Pipewire.defaultAudioSource
        if (source && source.audio) {
            source.audio.volume = clamped / 100
            if (source.audio.muted)
                source.audio.muted = false
        }
        MatusLogger.log("Aud", "Setting input volume to " + clamped + "%")
    }

    function toggleInputMute() {
        const source = Pipewire.defaultAudioSource
        if (source && source.audio)
            source.audio.muted = !source.audio.muted
        MatusLogger.log("Aud", "Toggling input mute")
    }

    function setDefaultSink(node) {
        if (!node)
            return
        MatusLogger.log("Aud", "Setting default sink to: " + (node.description || node.name))
        Pipewire.preferredDefaultAudioSink = node
    }

    function setDefaultSource(node) {
        if (!node)
            return
        MatusLogger.log("Aud", "Setting default source to: " + (node.description || node.name))
        Pipewire.preferredDefaultAudioSource = node
    }

    Component.onCompleted: {
        root.hasOutput = !!Pipewire.defaultAudioSink
        root.hasInput = !!Pipewire.defaultAudioSource
        if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
            root.outputVolume = Math.round(Pipewire.defaultAudioSink.audio.volume * 100)
            root.outputMuted = Pipewire.defaultAudioSink.audio.muted
        }
        if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
            root.inputVolume = Math.round(Pipewire.defaultAudioSource.audio.volume * 100)
            root.inputMuted = Pipewire.defaultAudioSource.audio.muted
        }
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(n => n !== null)
    }

    Connections {
        function onDefaultAudioSinkChanged() {
            root.hasOutput = !!Pipewire.defaultAudioSink
            if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
                root.outputVolume = Math.round(Pipewire.defaultAudioSink.audio.volume * 100)
                root.outputMuted = Pipewire.defaultAudioSink.audio.muted
            }
        }

        function onDefaultAudioSourceChanged() {
            root.hasInput = !!Pipewire.defaultAudioSource
            if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) {
                root.inputVolume = Math.round(Pipewire.defaultAudioSource.audio.volume * 100)
                root.inputMuted = Pipewire.defaultAudioSource.audio.muted
            }
        }

        target: Pipewire
    }

    Connections {
        function onVolumeChanged() {
            root.outputVolume = Math.round(Pipewire.defaultAudioSink.audio.volume * 100)
            root.hasOutput = true
        }

        function onMutedChanged() {
            root.outputMuted = Pipewire.defaultAudioSink.audio.muted
        }

        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        enabled: !!Pipewire.defaultAudioSink && !!Pipewire.defaultAudioSink.audio
    }

    Connections {
        function onVolumeChanged() {
            root.inputVolume = Math.round(Pipewire.defaultAudioSource.audio.volume * 100)
            root.hasInput = true
        }

        function onMutedChanged() {
            root.inputMuted = Pipewire.defaultAudioSource.audio.muted
        }

        target: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
        enabled: !!Pipewire.defaultAudioSource && !!Pipewire.defaultAudioSource.audio
    }

    Timer {
        id: osdSuppressTimer

        interval: 500
        onTriggered: root.osdSuppressed = false
    }
}

pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Services
import qs.Modules.AreaPicker.ScreenRecorder

IpcHandler {
    id: root

    function fullscreen(): string {
        MatusOverlays.recordFullscreenNow()
        return MatusRecorderService.isRecording ? "stopping" : "starting"
    }

    function region(): string {
        MatusOverlays.recordRequested(ScreenRecorder.Mode.Region)
        return MatusRecorderService.isRecording ? "stopping" : "picker"
    }

    function stop(): string {
        if (!MatusRecorderService.isRecording)
            return "idle"
        MatusRecorderService.stopRecording()
        return "stopped"
    }

    function pause(): string {
        if (!MatusRecorderService.isRecording)
            return "idle"
        MatusRecorderService.togglePause()
        return MatusRecorderService.isPaused ? "resumed" : "paused"
    }

    function status(): string {
        if (!MatusRecorderService.isRecording)
            return "idle"
        const state = MatusRecorderService.isPaused ? "paused" : "recording"
        return state + " " + MatusRecorderService.formattedElapsed
    }

    target: "record"
}

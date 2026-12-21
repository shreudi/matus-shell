pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core

IpcHandler {
    id: root

    function toggle(): void {
        MatusOverlays.toggleOverview()
    }

    function open(): void {
        MatusOverlays.openOverview()
    }

    function close(): void {
        MatusOverlays.closeOverview()
    }

    target: "overview"
}

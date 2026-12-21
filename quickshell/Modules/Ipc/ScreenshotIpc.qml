pragma ComponentBehavior: Bound

import Quickshell.Io
import qs.Core
import qs.Modules.AreaPicker.ScreenSnip

IpcHandler {
    id: root

    function fullscreen(): string {
        MatusOverlays.snipRequested(ScreenSnip.Mode.FullscreenNow)
        return "ok"
    }

    function region(): string {
        MatusOverlays.snipRequested(ScreenSnip.Mode.Region)
        return "ok"
    }

    target: "screenshot"
}

//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DropExpensiveFonts
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import Quickshell
import qs.Core
import qs.Services
import qs.Modules.Ipc
import qs.Modules.Lockscreen
import qs.Modules.Osd
import qs.Modules.Overview
import qs.Modules.Polkit
import qs.Modules.ScreenCorners
import qs.Modules.UnifiedShell
import qs.Modules.AreaPicker.ColorPicker
import qs.Modules.AreaPicker.ScreenOcr
import qs.Modules.AreaPicker.ScreenRecorder
import qs.Modules.AreaPicker.ScreenSnip
import qs.Modules.Background.BackgroundWidgets
import qs.Modules.Background.DesktopMenu
import qs.Modules.Background.EditMode
import qs.Modules.Background.Wallpaper

ShellRoot {
    // Force-instantiate boot-critical service singletons in one place.
    MatusStartService {}

    // IPC Handlers
    ShellIpc {}

    // Modules
    Wallpaper {}

    BackgroundWidgets {}

    DesktopMenuWindow {}

    EditModeChrome {}

    ReservationWindows {}

    UnifiedShell {
        id: unifiedShell
    }

    ScreenCorners {}

    ColorPicker {}

    ScreenSnip {}

    ScreenOcr {}

    ScreenRecorder {}

    Lockscreen {}

    WorkspaceOverview {}

    Osd {
        id: osdModule

        barRef: MatusOverlays.barContent
    }

    PolkitDialog {
        id: polkitDialog
    }
}

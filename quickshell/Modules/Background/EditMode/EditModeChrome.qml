pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core

// Edit-mode chrome surface, active only while presented
LazyLoader {
    active: MatusEditMode.presented

    EditModeChromeWindow {}
}

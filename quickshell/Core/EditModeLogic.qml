pragma Singleton

import "EditModeMath.js" as EditModeMath
import QtQuick
import Quickshell

// Forwards the pure EditModeMath.js helpers as a stable QML-facing API.
Singleton {
    id: root

    function viewportGeometry(input) {
        return EditModeMath.viewportGeometry(input)
    }

    function cardX(geometry, drawerT) {
        return EditModeMath.cardX(geometry, drawerT)
    }

    function atProgress(geometry, t, drawerT) {
        return EditModeMath.atProgress(geometry, t, drawerT)
    }

    function revealAt(reveal, centreX, spanW, band) {
        return EditModeMath.revealAt(reveal, centreX, spanW, band)
    }

    function anchorBeside(rect, panelW, panelH, winW, winH, spacingGap) {
        return EditModeMath.anchorBeside(rect, panelW, panelH, winW, winH, spacingGap)
    }

    function undoPush(stack, entry) {
        return EditModeMath.undoPush(stack, entry)
    }

    function undoPop(stack) {
        return EditModeMath.undoPop(stack)
    }

    function resolveEscape(state) {
        return EditModeMath.resolveEscape(state)
    }
}

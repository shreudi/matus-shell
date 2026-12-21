pragma ComponentBehavior: Bound

import QtQuick

// Open-motion state latched at open (Morph with dock, Slide without).
Item {
    id: root

    property bool isSlide: false
    property int slideWidth: 0
    property int slideHeight: 0
    property bool dockEnabled: true
    property bool launcherActive: false
    property real revealProgress: 0
    property var launcherItem: null

    // Latch before open flips target width from dock to launcher.
    function latchMotion() {
        if (!launcherActive) {
            isSlide = !dockEnabled
            slideWidth = 0
            slideHeight = 0
        }
    }

    onLauncherActiveChanged: {
        if (launcherActive)
            latchMotion()
        else if (isSlide && launcherItem) {
            slideWidth = launcherItem.implicitWidth
            slideHeight = launcherItem.implicitHeight
        }
    }

    onRevealProgressChanged: {
        if (revealProgress === 0)
            isSlide = false
    }
}

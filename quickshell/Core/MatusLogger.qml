pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick

QtObject {
    id: root

    property bool debug: false

    function log(tag, msg) {
        if (root.debug)
            console.log("[" + tag + "] " + msg)
    }

    function warn(tag, msg) {
        if (root.debug)
            console.warn("[" + tag + "] WARNING: " + msg)
    }

    function error(tag, msg) {
        console.error("[" + tag + "] ERROR: " + msg)
    }
}

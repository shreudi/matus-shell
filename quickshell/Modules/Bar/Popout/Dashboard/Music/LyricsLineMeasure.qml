pragma ComponentBehavior: Bound

import QtQuick
import qs.Components.Visual

// Probe exposing advanceWidth/lineHeight for LyricsModel measuring.
Item {
    id: measure

    property alias size: probe.size
    property alias weight: probe.weight
    property alias italic: probe.font.italic
    readonly property real lineHeight: probe.implicitHeight

    function advanceWidth(text) {
        probe.text = text
        return probe.implicitWidth
    }

    visible: false

    MatusText {
        id: probe

        visible: false
        text: "Ag"
        renderType: Text.QtRendering
        lineHeight: 1.25
        wrapMode: Text.NoWrap
    }
}

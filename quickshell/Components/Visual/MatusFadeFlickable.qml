pragma ComponentBehavior: Bound

import QtQuick

// Self-masking Flickable with edge-fade effect gated on visibility and overflow
Flickable {
    id: root

    property int orientation: flickableDirection === Flickable.HorizontalFlick ? Qt.Horizontal : Qt.Vertical
    property bool fadeEnabled: true
    property bool fadeTop: true
    property bool fadeBottom: true
    property bool fadeLeft: true
    property bool fadeRight: true
    property real trackpadScrollMultiplier: 3.2

    flickableDirection: Flickable.VerticalFlick
    clip: true
    layer.enabled: root.fadeEnabled && visible && (root.orientation === Qt.Horizontal ? contentWidth > width : contentHeight > height)
    layer.effect: MatusFadeEffect {
        view: root
        orientation: root.orientation
        fadeTop: root.fadeTop
        fadeBottom: root.fadeBottom
        fadeLeft: root.fadeLeft
        fadeRight: root.fadeRight
    }

    MatusTrackpadWheel {
        flickable: root
        multiplier: root.trackpadScrollMultiplier
        enabled: root.interactive && root.orientation === Qt.Vertical
    }
}

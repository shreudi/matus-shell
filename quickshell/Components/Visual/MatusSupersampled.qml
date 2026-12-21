pragma ComponentBehavior: Bound

import QtQuick

// Supersampling wrapper that expands internal layout by renderScale and counter-scales back.
Item {
    id: root

    property real renderScale: 1.0
    default property alias content: holder.data

    readonly property real _effectiveScale: Math.max(1.0, Math.min(3.0, root.renderScale))

    implicitWidth: holder.children.length > 0 ? holder.children[0].implicitWidth : 0
    implicitHeight: holder.children.length > 0 ? holder.children[0].implicitHeight : 0

    // Counter-scaled high-resolution container
    Item {
        id: holder

        width: root.width * root._effectiveScale
        height: root.height * root._effectiveScale
        transformOrigin: Item.TopLeft
        scale: 1.0 / root._effectiveScale
    }
}

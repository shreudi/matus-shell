pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations

// Connected notification card segment with dynamic corner radii.
Rectangle {
    id: root

    property real topFree: 1.0
    property real bottomFree: 1.0
    property bool isCritical: false
    property color customColor: Qt.rgba(0, 0, 0, 0)
    property bool animatedCorners: true

    color: customColor.a > 0 ? customColor : (isCritical ? Theming.errorContainer : Theming.surfaceContainerHigh)
    topLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root.topFree
    topRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root.topFree
    bottomLeftRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root.bottomFree
    bottomRightRadius: Theming.radiusTrack + (Theming.radiusLg - Theming.radiusTrack) * root.bottomFree

    Behavior on color {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    Behavior on topLeftRadius {
        enabled: root.animatedCorners

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on topRightRadius {
        enabled: root.animatedCorners

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomLeftRadius {
        enabled: root.animatedCorners

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    Behavior on bottomRightRadius {
        enabled: root.animatedCorners

        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }
}

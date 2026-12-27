pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Components.Shapes

// Unclipped offscreen drop shadow for non-rectangular MaterialShape background widgets
Item {
    id: root

    property bool active: false
    property int shape: MaterialShape.Shape.Circle
    property string shapeString: ""
    property real shapeRotation: 0
    property color shadowColor: Theming.shadow
    property real shadowOpacity: MatusWidgetRegistry.widgetShadowOpacity
    property int shadowBlurMax: Math.round(MatusWidgetRegistry.widgetShadowBlur)
    property real shadowBlur: MatusWidgetRegistry.widgetShadowBlurNormalized
    property real shadowOffsetY: MatusWidgetRegistry.widgetShadowOffsetY

    readonly property int _pad: Math.ceil(root.shadowBlurMax + Math.abs(root.shadowOffsetY))

    Loader {
        anchors.fill: parent
        anchors.margins: -root._pad
        active: root.visible && root.active

        sourceComponent: Item {
            anchors.fill: parent

            // Invisible shape silhouette centered inside the padded area so blur is never clipped
            Item {
                id: caster

                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true

                MaterialShape {
                    anchors.centerIn: parent
                    width: root.width
                    height: root.height
                    shape: root.shape
                    shapeString: root.shapeString
                    rotation: root.shapeRotation
                    color: Theming.shadow
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: caster
                shadowEnabled: true
                shadowColor: root.shadowColor
                shadowOpacity: root.shadowOpacity
                blurMax: root.shadowBlurMax
                shadowBlur: root.shadowBlur
                shadowHorizontalOffset: 0
                shadowVerticalOffset: root.shadowOffsetY
            }
        }
    }
}

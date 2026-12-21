pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations

// Text label with vertical slide and fade transition on text changes.
Item {
    id: root

    property string text: ""
    property color color: Theming.surfaceOn
    property int weight: MatusText.Weight.Regular
    property int size: Theming.fontSizeSmall
    property string family: Theming.fontFamily
    property var axes: null
    property var features: ({})
    property int elide: Text.ElideNone
    property int horizontalAlignment: Text.AlignLeft
    property int verticalAlignment: Text.AlignVCenter
    property int renderType: -1
    property real swapShift: Math.round(6 * Theming.paddingMultiplier)
    property bool animated: true

    property string _shownText: ""

    function beginSwap() {
        if (root.text === root._shownText)
            return
        if (!root.animated || !root.visible || root._shownText === "") {
            swapAnim.stop()
            swapSlide.y = 0
            label.opacity = 1
            root._shownText = root.text
            return
        }
        swapAnim.restart()
    }

    onTextChanged: root.beginSwap()

    implicitWidth: Math.min(Layout.maximumWidth > 0 ? Layout.maximumWidth : Infinity, label.implicitWidth)
    implicitHeight: label.implicitHeight
    clip: true

    Component.onCompleted: {
        root._shownText = root.text
    }

    MatusText {
        id: label

        anchors.fill: parent
        text: root._shownText
        color: root.color
        weight: root.weight
        size: root.size
        family: root.family
        axes: root.axes
        features: root.features
        elide: root.elide
        horizontalAlignment: root.horizontalAlignment
        verticalAlignment: root.verticalAlignment
        renderType: root.renderType >= 0 ? root.renderType : (label.transformed ? Text.QtRendering : Text.NativeRendering)
        transform: Translate {
            id: swapSlide
        }
    }

    SequentialAnimation {
        id: swapAnim

        // Exit
        ParallelAnimation {
            NumberAnimation {
                target: swapSlide
                property: "y"
                to: -root.swapShift
                duration: MatusMotion.durationFastEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardAccel
            }

            NumberAnimation {
                target: label
                property: "opacity"
                to: 0
                duration: MatusMotion.durationFastEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardAccel
            }
        }

        ScriptAction {
            script: {
                root._shownText = root.text
            }
        }

        // Enter
        ParallelAnimation {
            NumberAnimation {
                target: swapSlide
                property: "y"
                from: root.swapShift
                to: 0
                duration: MatusMotion.durationDefaultEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardDecel
            }

            NumberAnimation {
                target: label
                property: "opacity"
                to: 1
                duration: MatusMotion.durationDefaultEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MatusMotion.curveStandardDecel
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Visual
import qs.Modules.Bar

// Recording indicator chip with pulsing glyph and elapsed time.
Rectangle {
    id: root

    property int orientation: 0

    readonly property color recordRed: Theming.error

    visible: MatusRecorderService.isRecording
    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    implicitWidth: recordingRow.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
    implicitHeight: Math.round(24 * Theming.paddingMultiplier)
    radius: Theming.radiusPill
    color: Theming.withAlpha(root.recordRed, 0.16)

    RowLayout {
        id: recordingRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: Theming.iconSizeSm
            text: MatusRecorderService.isPaused ? "pause" : "radio_button_checked"
            color: root.recordRed

            SequentialAnimation on opacity {
                running: MatusRecorderService.isRecording && !MatusRecorderService.isPaused
                loops: Animation.Infinite

                NumberAnimation {
                    to: Theming.opacityDisabled
                    duration: MatusMotion.durationLong2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandard
                }

                NumberAnimation {
                    to: 1.0
                    duration: MatusMotion.durationLong2
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: MatusMotion.curveStandard
                }
            }
        }

        MatusText {
            visible: root.orientation !== BarGeometry.Orientation.Vertical
            Layout.alignment: Qt.AlignVCenter
            verticalAlignment: Text.AlignVCenter
            text: MatusRecorderService.formattedElapsed
            family: Theming.fontFamilyMono
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            color: Theming.surfaceOn
        }
    }
}

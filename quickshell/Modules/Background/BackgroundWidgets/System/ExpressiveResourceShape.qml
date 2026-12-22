pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual

// Expressive M3 shape resource gauge with liquid wave fill and optional temperature badge.
Item {
    id: root

    property real shapeSize: 112
    property real renderScale: 1.0
    property int shape: MaterialShape.Shape.Pentagon
    property string iconName: ""
    property real valuePercent: 0
    property string badgeText: ""
    property bool badgeWarning: false
    property bool isWarning: false
    property bool waveEnabled: true
    property real phase: 0
    property color containerColor: Theming.primaryContainer
    property color accentColor: Theming.primary
    property color valueColor: Theming.primaryContainerOn

    readonly property real _effectiveScale: Math.max(1.0, Math.min(3.0, root.renderScale))
    readonly property real _targetFill: Math.max(0.03, Math.min(0.97, root.valuePercent / 100))
    readonly property real _targetAmplitude: root.waveEnabled ? 3.5 : 0
    readonly property color _activeContainer: root.isWarning ? Theming.errorContainer : root.containerColor
    readonly property color _activeAccent: root.isWarning ? Theming.error : root.accentColor
    readonly property color _activeValueColor: root.isWarning ? Theming.errorContainerOn : root.valueColor
    readonly property color _activeWaveColor: root._blendOpaque(root._activeContainer, root._activeAccent, 0.36)
    readonly property color _activeBadgeColor: root.badgeWarning ? Theming.errorContainer : Theming.surfaceContainerHighest
    readonly property color _activeBadgeOnColor: root.badgeWarning ? Theming.errorContainerOn : Theming.surfaceOn

    property real _fillLevel: _targetFill
    property real _amplitude: _targetAmplitude

    function _blendOpaque(baseColor: color, topColor: color, alpha: real): color {
        var a = Math.max(0, Math.min(1, alpha))
        var inv = 1.0 - a
        return Qt.rgba(baseColor.r * inv + topColor.r * a, baseColor.g * inv + topColor.g * a, baseColor.b * inv + topColor.b * a, 1.0)
    }

    implicitWidth: root.shapeSize
    implicitHeight: root.shapeSize
    width: implicitWidth
    height: implicitHeight

    Behavior on _fillLevel {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on _amplitude {
        NumberAnimation {
            duration: MatusMotion.durationFastEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultEffects
        }
    }

    MatusSupersampled {
        anchors.fill: parent
        renderScale: root._effectiveScale

        Item {
            id: surface

            readonly property real _s: root._effectiveScale
            readonly property real _scaledSize: root.shapeSize * _s

            width: _scaledSize
            height: _scaledSize

            // Shape silhouette with GPU wavy liquid fill
            LiquidShape {
                id: liquidShape

                anchors.fill: parent
                implicitSize: surface._scaledSize
                shape: root.shape
                fillLevel: root._fillLevel
                waves: 3.5
                customPhase: root.phase
                customAmplitude: root._amplitude * surface._s
                backdropColor: root._activeContainer
                waveColor: root._activeWaveColor
                active: false

                Behavior on backdropColor {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on waveColor {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                // Centered icon and large percentage readout
                Column {
                    anchors.centerIn: parent
                    spacing: Math.round(-4 * surface._s)

                    MatusIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.iconName
                        font.pixelSize: Math.round(20 * surface._s)
                        fill: 1
                        color: root._activeAccent

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    MatusText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(root.valuePercent) + "%"
                        color: root._activeValueColor
                        font.pixelSize: Math.round(32 * surface._s)
                        axes: ({
                                "wght": 600,
                                "wdth": 55,
                                "ROND": 25
                            })

                        Behavior on color {
                            MatusColorAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }
                }
            }

            // Overlapping temperature/status badge at the top-right shoulder
            MaterialShape {
                id: tempBadge

                readonly property real _rawSize: Math.round(tempLabel.implicitHeight * 2.2)
                readonly property real _evenSize: _rawSize % 2 === 0 ? _rawSize : _rawSize + 1

                visible: root.badgeText !== ""
                x: surface._scaledSize - implicitSize + Math.round(6 * surface._s)
                y: Math.round(-6 * surface._s)
                implicitSize: _evenSize
                shape: root.badgeWarning ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Circle
                color: root._activeBadgeColor

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                MatusText {
                    id: tempLabel

                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: Math.round(font.pixelSize * 0.04)
                    text: root.badgeText
                    color: root._activeBadgeOnColor
                    font.pixelSize: Math.round(16 * surface._s)
                    axes: ({
                            "wght": 500,
                            "wdth": 60,
                            "ROND": 25
                        })

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }
                }
            }
        }
    }
}

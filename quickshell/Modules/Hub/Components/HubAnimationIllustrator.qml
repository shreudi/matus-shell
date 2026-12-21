pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Sliders
import qs.Components.Visual
import qs.Modules.Hub

// Illustrator for M3 expressive motion tokens featuring shapes, sliders, switches, buttons, and progress indicators
MatusConnectedRect {
    id: root

    property var tone: null
    property real _demoSliderValue: 0.65
    property bool _demoToggleState: true
    property bool _demoButtonActive: false
    property bool _demoButtonPressed: false
    property int _sliderStepIdx: 0
    property bool pageShown: true

    readonly property bool _isPageShown: pageShown && root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property var _hubTone: effTone
    readonly property color accColor: effTone.acc
    readonly property color accOnColor: effTone.accOn
    readonly property color textColor: effTone.on
    readonly property color textVariantColor: effTone.onVariant ?? effTone.on
    readonly property var sliderTargetValues: [0.75, 0.30, 0.85, 0.40, 0.65, 0.20]

    readonly property int effectiveDuration: MatusMotion.durationFastSpatial
    readonly property var effectiveCurve: MatusMotion.curveFastSpatial

    function triggerCycle() {
        root._demoToggleState = !root._demoToggleState
        root._sliderStepIdx = (root._sliderStepIdx + 1) % root.sliderTargetValues.length

        // Simulate tactile button press and release
        buttonClickAnim.restart()

        // Animate slider glide
        sliderAnim.stop()
        sliderAnim.from = root._demoSliderValue
        sliderAnim.to = root.sliderTargetValues[root._sliderStepIdx]
        sliderAnim.duration = root.effectiveDuration
        sliderAnim.easing.bezierCurve = root.effectiveCurve
        sliderAnim.start()
    }

    implicitWidth: parent ? parent.width : 0
    implicitHeight: Math.round(236 * Theming.paddingMultiplier)
    Layout.fillWidth: true

    // Continuous animation cycle throttled to visible open page
    Timer {
        id: cycleTimer

        interval: 1800
        running: root.enabled && root._isPageShown
        repeat: true
        triggeredOnStart: true
        onTriggered: root.triggerCycle()
    }

    // Button click simulation: down press then release
    SequentialAnimation {
        id: buttonClickAnim

        ScriptAction {
            script: root._demoButtonPressed = true
        }

        PauseAnimation {
            duration: MatusMotion.durationFastEffects
        }

        ScriptAction {
            script: {
                root._demoButtonPressed = false
                root._demoButtonActive = !root._demoButtonActive
            }
        }
    }

    // Slider glide animation
    NumberAnimation {
        id: sliderAnim

        target: root
        property: "_demoSliderValue"
        easing.type: Easing.BezierSpline
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(14 * Theming.paddingMultiplier)

        // Interactive Showcase Stage
        Rectangle {
            id: stageFrame

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Math.round(14 * Theming.radiusMultiplier)
            color: Theming.withAlpha(root.effTone.frame, 0.60)

            // Clipped stage container
            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.round(12 * Theming.radiusMultiplier)
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(14 * Theming.paddingMultiplier)
                    spacing: Math.round(20 * Theming.spacingMultiplier)

                    // Left Column: MaterialLoadingIndicator Morphing Centerpiece
                    Item {
                        Layout.preferredWidth: Math.round(120 * Theming.paddingMultiplier)
                        Layout.fillHeight: true

                        MaterialLoadingIndicator {
                            id: loader

                            anchors.centerIn: parent
                            implicitSize: Math.round(88 * Theming.paddingMultiplier)
                            containerColor: Theming.withAlpha(root.accColor, 0.12)
                            shapeColor: root.accColor
                            loading: root.enabled && root._isPageShown
                        }

                        MatusText {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Material Shape"
                            size: Theming.fontSizeSmallest
                            weight: MatusText.Weight.Regular
                            color: root.textVariantColor
                            opacity: 0.60
                        }

                        TapHandler {
                            onTapped: {
                                cycleTimer.restart()
                                root.triggerCycle()
                            }
                        }
                    }

                    // Right Column: Interactive Animated M3 Suite
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Math.round(10 * Theming.spacingMultiplier)

                        // Row 1: Interactive Button (with simulated click) + Chip + Toggle Switch
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * Theming.spacingMultiplier)

                            // Expressive Toggle Switch
                            MatusToggleSwitch {
                                checked: root._demoToggleState
                                tone: root.effTone
                                onToggled: {
                                    cycleTimer.restart()
                                    root._demoToggleState = !root._demoToggleState
                                }
                            }

                            // Action Button with simulated click (wrapper handles demo scale/nudge so MatusButton keeps its own press/hover bindings)
                            Item {
                                implicitWidth: demoButton.implicitWidth
                                implicitHeight: demoButton.implicitHeight
                                scale: root._demoButtonPressed ? 0.93 : 1.0
                                transformOrigin: Item.Center

                                transform: Translate {
                                    y: root._demoButtonPressed ? Math.round(1.5 * Theming.paddingMultiplier) : 0

                                    Behavior on y {
                                        MatusAnim {
                                            type: MatusAnim.FastSpatial
                                        }
                                    }
                                }

                                Behavior on scale {
                                    MatusAnim {
                                        type: MatusAnim.FastSpatial
                                    }
                                }

                                MatusButton {
                                    id: demoButton

                                    anchors.fill: parent
                                    text: root._demoButtonActive ? "Confirmed" : "Confirm"
                                    textAlignment: Text.AlignHCenter
                                    size: MatusButton.Size.XS
                                    active: root._demoButtonActive
                                    tone: root.effTone

                                    onClicked: {
                                        cycleTimer.restart()
                                        root.triggerCycle()
                                    }
                                }
                            }
                        }

                        // Row 2: Fluid Spatial Slider
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * Theming.spacingMultiplier)

                            MatusSlider {
                                Layout.fillWidth: true
                                value: root._demoSliderValue
                                from: 0.0
                                to: 1.0
                                variant: MatusSlider.Variant.M
                                tone: root.effTone
                                onMoved: {
                                    cycleTimer.restart()
                                    sliderAnim.stop()
                                    root._demoSliderValue = value
                                }
                            }
                        }

                        // Row 3: Determinate Progress Bar + Circular Progress + Cookie Icon Button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(10 * Theming.spacingMultiplier)

                            MatusProgressIndicator {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                progress: root._demoSliderValue
                                progressColor: root.accColor
                                trackColor: Theming.withAlpha(root.accColor, 0.16)
                                thickness: Math.round(6 * Theming.paddingMultiplier)
                            }

                            MatusCircularProgress {
                                size: Math.round(28 * Theming.paddingMultiplier)
                                thickness: Math.round(3.5 * Theming.paddingMultiplier)
                                value: root._demoSliderValue
                                indicatorColor: root.accColor
                                trackColor: Theming.withAlpha(root.accColor, 0.16)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            MatusCircularProgress {
                                type: MatusCircularProgress.Type.Wavy
                                size: Math.round(28 * Theming.paddingMultiplier)
                                thickness: Math.round(3.5 * Theming.paddingMultiplier)
                                value: root._demoSliderValue
                                indicatorColor: root.accColor
                                trackColor: Theming.withAlpha(root.accColor, 0.16)
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }
            }
        }
    }
}

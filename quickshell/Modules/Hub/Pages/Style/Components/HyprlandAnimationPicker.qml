pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// 5-card animation profile selector with static cubic-bezier curve sparklines.
MatusConnectedRect {
    id: root

    property string currentProfile: "m3-expressive"
    property bool isOverridden: false

    property string _pendingHoverProfile: ""

    readonly property var _profiles: [
        {
            id: "m3-expressive",
            label: "M3 Expressive",
            desc: "Springy overshoot",
            bezier: [0.38, 1.21, 0.22, 1.0]
        },
        {
            id: "m3-hybrid",
            label: "M3 Hybrid",
            desc: "Balanced snap",
            bezier: [0.22, 1.08, 0.26, 1.0]
        },
        {
            id: "m3-emphasized",
            label: "M3 Emphasized",
            desc: "Asymmetric accel/decel",
            bezier: [0.05, 0.7, 0.1, 1.0]
        },
        {
            id: "m3-standard",
            label: "M3 Standard",
            desc: "Clean accel/decel",
            bezier: [0.0, 0.0, 0.0, 1.0]
        },
        {
            id: "simple",
            label: "Simple",
            desc: "Direct & linear",
            bezier: [0.35, 0.35, 0.65, 0.65]
        }
    ]

    signal profileSelected(string profileId)
    signal profileHovered(string profileId)
    signal resetClicked

    implicitHeight: contentCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

    Timer {
        id: hoverDebounce

        interval: MatusMotion.durationShort2
        onTriggered: {
            if (root._pendingHoverProfile !== "")
                root.profileHovered(root._pendingHoverProfile)
        }
    }

    ColumnLayout {
        id: contentCol

        anchors.fill: parent
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(10 * Theming.spacingMultiplier)

            HubIllustratorHeader {
                Layout.fillWidth: true
                icon: "animation"
                shape: MaterialShape.Shape.Cookie9Sided
                title: "Animation style"
                subtitle: "Hover any card to preview its motion curve above"
                tone: root.effTone
            }

            MatusResetButton {
                Layout.alignment: Qt.AlignVCenter
                tone: root.effTone
                isModified: root.isOverridden
                onClicked: root.resetClicked()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Math.round(8 * Theming.spacingMultiplier)
            rowSpacing: Math.round(8 * Theming.spacingMultiplier)

            Repeater {
                model: root._profiles

                Rectangle {
                    id: card

                    required property var modelData
                    readonly property bool selected: root.currentProfile === modelData.id
                    readonly property color fgColor: card.selected ? root.effTone.accOn : root.effTone.on
                    readonly property color mutedColor: card.selected ? Theming.withAlpha(root.effTone.accOn, 0.78) : root.effTone.onVariant

                    Layout.fillWidth: true
                    implicitHeight: Math.round(88 * Theming.paddingMultiplier)
                    radius: Math.round(16 * Theming.radiusMultiplier)
                    color: {
                        if (card.selected)
                            return root.effTone.acc
                        if (cardMouse.containsPress)
                            return Theming.mix(root.effTone.on, root.effTone.well, Theming.opacityPress)
                        if (cardMouse.containsMouse)
                            return Theming.mix(root.effTone.on, root.effTone.well, Theming.opacityHover)
                        return root.effTone.well
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                        spacing: Math.round(10 * Theming.spacingMultiplier)

                        // Static bezier curve sparkline
                        Canvas {
                            id: sparkline

                            readonly property color strokeColor: card.fgColor
                            readonly property color guideColor: Theming.withAlpha(card.fgColor, 0.25)

                            Layout.preferredWidth: Math.round(52 * Theming.paddingMultiplier)
                            Layout.preferredHeight: Math.round(44 * Theming.paddingMultiplier)
                            Layout.alignment: Qt.AlignVCenter

                            onStrokeColorChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const scale = Theming.paddingMultiplier
                                const pad = 6 * scale
                                const w = width - pad * 2
                                const h = height - pad * 2
                                const b = card.modelData.bezier
                                const yScale = h * 0.76
                                const yBase = pad + h * 0.88

                                // Baseline grid
                                ctx.strokeStyle = sparkline.guideColor
                                ctx.lineWidth = Math.max(1, scale)
                                ctx.beginPath()
                                ctx.moveTo(pad, yBase)
                                ctx.lineTo(pad + w, yBase)
                                ctx.moveTo(pad, yBase - yScale)
                                ctx.lineTo(pad + w, yBase - yScale)
                                ctx.stroke()

                                // Cubic bezier curve
                                ctx.strokeStyle = sparkline.strokeColor
                                ctx.lineWidth = 2.4 * scale
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.moveTo(pad, yBase)
                                ctx.bezierCurveTo(pad + b[0] * w, yBase - b[1] * yScale, pad + b[2] * w, yBase - b[3] * yScale, pad + w, yBase - yScale)
                                ctx.stroke()

                                // Start & end dots
                                ctx.fillStyle = sparkline.strokeColor
                                ctx.beginPath()
                                ctx.arc(pad, yBase, 2.5 * scale, 0, Math.PI * 2)
                                ctx.arc(pad + w, yBase - yScale, 2.5 * scale, 0, Math.PI * 2)
                                ctx.fill()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: Math.round(2 * Theming.spacingMultiplier)

                            MatusText {
                                Layout.fillWidth: true
                                text: card.modelData.label
                                color: card.fgColor
                                size: Math.round(13 * Theming.fontMultiplier)
                                weight: MatusText.Weight.DemiBold
                                elide: Text.ElideRight
                            }

                            MatusText {
                                Layout.fillWidth: true
                                text: card.modelData.desc
                                color: card.mutedColor
                                size: Math.round(11 * Theming.fontMultiplier)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MatusRipple {
                        id: ripple

                        anchors.fill: parent
                        cornerRadius: card.radius
                        rippleColor: card.fgColor
                    }

                    MouseArea {
                        id: cardMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            root._pendingHoverProfile = card.modelData.id
                            hoverDebounce.restart()
                        }
                        onExited: {
                            if (root._pendingHoverProfile === card.modelData.id) {
                                root._pendingHoverProfile = ""
                                hoverDebounce.stop()
                            }
                        }
                        onPressed: mouse => ripple.triggerRipple(mouse.x, mouse.y)
                        onReleased: ripple.fadeRipple()
                        onCanceled: ripple.fadeRipple()
                        onClicked: {
                            hoverDebounce.stop()
                            if (!card.selected)
                                root.profileSelected(card.modelData.id)
                        }
                    }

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

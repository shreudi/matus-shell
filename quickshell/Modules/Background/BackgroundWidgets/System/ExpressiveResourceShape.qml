pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// Expressive M3 shape resource gauge with liquid wave fill and optional temperature badge.
Item {
    id: root

    required property BackgroundWidgetRoot widgetRoot
    property real shapeSize: 112
    property real renderScale: 1.0
    property real effectiveScale: 1.0
    property string style: "material"
    property real canvasX: 0
    property real canvasY: 0
    property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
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
    property real borderWidth: 0
    property color borderColor: "transparent"
    property bool showShadows: false
    property color shadowColor: Theming.shadow
    property real shadowOpacity: 0.5
    property int shadowBlurMax: 36
    property real shadowBlur: 0.8
    property real shadowOffsetY: 10

    readonly property string _normalizedStyle: MatusWidgetRegistry.normalizeWidgetStyle(root.style)
    readonly property bool _isMaterial: root._normalizedStyle === "material"
    readonly property bool _isWallpaper: root._normalizedStyle === "wallpaper"
    readonly property bool _isBlur: root._normalizedStyle === "blur"
    readonly property bool _isLiquid: root._normalizedStyle === "liquid"
    readonly property real _effectiveScale: Math.max(1.0, Math.min(3.0, root.renderScale))
    readonly property real _targetFill: Math.max(0.03, Math.min(0.97, root.valuePercent / 100))
    readonly property real _targetAmplitude: root.waveEnabled ? 3.5 : 0
    readonly property string _wallpaperSource: MatusWallpaperService.stillImageUrl
    readonly property color _activeContainer: root._isMaterial ? (root.isWarning ? Theming.errorContainer : root.containerColor) : "transparent"
    readonly property color _activeAccent: root.isWarning ? Theming.error : root.accentColor
    readonly property color _activeValueColor: root.isWarning ? Theming.errorContainerOn : (root._isMaterial ? root.valueColor : Theming.surfaceOn)
    readonly property color _activeWaveColor: root._isMaterial ? root._blendOpaque(root._activeContainer, root._activeAccent, 0.36) : Theming.withAlpha(root._activeAccent, 0.42)
    readonly property color _activeBadgeColor: root.badgeWarning ? Theming.errorContainer : (root._isMaterial ? Theming.surfaceContainerHighest : Theming.withAlpha(Theming.surfaceContainer, root._isWallpaper ? 0.85 : 0.82))
    readonly property color _activeBadgeOnColor: root.badgeWarning ? Theming.errorContainerOn : Theming.surfaceOn
    readonly property color _wallpaperTintColor: root.isWarning ? Theming.withAlpha(Theming.errorContainer, 0.45) : Theming.withAlpha(Theming.surfaceContainer, root._wallpaperSource !== "" ? 0.70 : 0.85)
    readonly property color _blurTintColor: root.isWarning ? Theming.withAlpha(Theming.errorContainer, 0.35) : "transparent"
    readonly property color _activeBackdropTint: root._isWallpaper ? root._wallpaperTintColor : root._blurTintColor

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
        MatusAnim {
            type: MatusAnim.DefaultSpatial
        }
    }

    Behavior on _amplitude {
        MatusAnim {
            type: MatusAnim.FastEffects
        }
    }

    // Unclipped drop shadow behind M3 shape silhouette (outside MatusSupersampled)
    BackgroundWidgetShapeShadow {
        anchors.fill: parent
        z: -1
        active: root.showShadows
        shape: root.shape
        shadowColor: root.shadowColor
        shadowOpacity: root.shadowOpacity
        shadowBlurMax: root.shadowBlurMax
        shadowBlur: root.shadowBlur
        shadowOffsetY: root.shadowOffsetY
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

            // Shape-masked backdrop shared by wallpaper, blur, and liquid presets
            Loader {
                anchors.fill: parent
                active: root._isWallpaper || root._isBlur || root._isLiquid
                sourceComponent: maskedBackdrop
            }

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

            // Outer shape border overlay
            MaterialShapeBorder {
                anchors.fill: parent
                shape: root.shape
                borderWidth: root.borderWidth * surface._s
                borderColor: root.borderColor
                visible: root.borderWidth > 0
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

    // Single shared shape-mask wrapper for both wallpaper and blur presets
    Component {
        id: maskedBackdrop

        Item {
            anchors.fill: parent

            MaterialShape {
                id: backdropMask

                anchors.fill: parent
                visible: false
                layer.enabled: root.visible
                layer.smooth: true
                shape: root.shape
                color: "black"
            }

            Item {
                anchors.fill: parent
                layer.enabled: root.visible
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: backdropMask
                    maskSpreadAtMin: 1
                    maskThresholdMin: 0.5
                }

                Loader {
                    anchors.fill: parent
                    sourceComponent: root._isBlur ? blurContent : (root._isLiquid ? liquidContent : wallpaperContent)
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root._activeBackdropTint.a > 0
                    color: root._activeBackdropTint
                }
            }
        }
    }

    // Ambient wallpaper preset content: blurred wallpaper
    Component {
        id: wallpaperContent

        Item {
            anchors.fill: parent

            Image {
                id: bgSourceWallpaper

                anchors.fill: parent
                source: root._wallpaperSource
                sourceSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSourceWallpaper
                blurEnabled: true
                blur: 1.0
                saturation: 0.25
                brightness: -0.20
                visible: root._wallpaperSource !== ""
                opacity: 0.65
            }
        }
    }

    // Frosted blur preset content: live bokeh dither blur
    Component {
        id: blurContent

        // Inside the supersampled holder layout is already ×renderScale, so the
        // shader's layout→screen factor is effectiveScale/_effectiveScale.
        MatusDitherBlur {
            anchors.fill: parent
            cornerRadius: 0
            canvasX: root.canvasX
            canvasY: root.canvasY
            screenWidth: root.screenWidth
            screenHeight: root.screenHeight
            visualScale: root.effectiveScale / root._effectiveScale
        }
    }

    // Liquid glass preset content: refractive wallpaper shader (rim disabled for non-rect silhouette)
    Component {
        id: liquidContent

        BackgroundWidgetLiquidGlass {
            readonly property real _scaleFactor: Math.max(0.01, root.effectiveScale / root._effectiveScale)

            anchors.fill: parent
            widgetRoot: root.widgetRoot
            rimEnabled: false
            radius: 0
            screenX: root.canvasX / _scaleFactor
            screenY: root.canvasY / _scaleFactor
            screenWidth: root.screenWidth / _scaleFactor
            screenHeight: root.screenHeight / _scaleFactor
        }
    }
}

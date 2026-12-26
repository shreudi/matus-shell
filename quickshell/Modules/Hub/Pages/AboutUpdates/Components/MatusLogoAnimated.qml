pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.Core
import qs.Services
import qs.Components.Animations

// Interactive two-path Matus logo with staggered snap-together reveal and spring hover/click response.
Item {
    id: root

    property color color: Theming.primary
    property bool interactive: true
    property bool autoReveal: true
    readonly property alias hovered: hoverArea.containsMouse

    // Inlined two-path geometry from quickshell/assets/icons/matus-logo.svg for independent glyph animation
    // Tight crop of viewBox 0..1024 around glyph-0 (248..572) and glyph-1 (521..775), y: 318..706
    readonly property real _contentWidth: 530
    readonly property real _contentHeight: 392
    readonly property real _centerX: 511.5
    readonly property real _centerY: 512
    readonly property real _logoScale: Math.min(width / _contentWidth, height / _contentHeight)

    property real _hoverFactor: (root.interactive && hoverArea.containsMouse) ? 1.0 : 0.0
    property real _enterLeft: 0.0
    property real _enterRight: 0.0
    property real _enterLeftOpacity: 0.0
    property real _enterRightOpacity: 0.0
    property real _snapPulse: 1.0
    property real _clickSplit: 0.0
    property real _clickScale: 1.0

    signal clicked

    function playReveal(): void {
        root._enterLeft = 0.0
        root._enterRight = 0.0
        root._enterLeftOpacity = 0.0
        root._enterRightOpacity = 0.0
        root._snapPulse = 1.0
        entranceAnim.restart()
    }

    function playBounce(): void {
        clickBounceAnim.restart()
    }

    implicitWidth: Math.round(72 * Theming.paddingMultiplier)
    implicitHeight: Math.round(54 * Theming.paddingMultiplier)

    Component.onCompleted: {
        if (root.autoReveal && root.visible) {
            playReveal()
        } else if (!root.autoReveal) {
            root._enterLeft = 0.0
            root._enterRight = 0.0
            root._enterLeftOpacity = 0.0
            root._enterRightOpacity = 0.0
        } else {
            root._enterLeft = 1.0
            root._enterRight = 1.0
            root._enterLeftOpacity = 1.0
            root._enterRightOpacity = 1.0
        }
    }

    // Playful split offset shared between reveal, hover, and click animations
    Item {
        id: stage

        anchors.centerIn: parent
        width: 1024
        height: 1024
        scale: root._logoScale * root._clickScale * root._snapPulse
        transformOrigin: Item.Center

        Shape {
            id: leftGlyph

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: Math.max(0.0, Math.min(1.0, root._enterLeftOpacity))
            transformOrigin: Item.Center
            scale: 0.62 + 0.38 * root._enterLeft

            transform: [
                Translate {
                    x: (-root._centerX + 512) - (1.0 - root._enterLeft) * 190 - root._hoverFactor * 28 - root._clickSplit * 58
                    y: (-root._centerY + 512) + (1.0 - root._enterLeft) * 58 - root._hoverFactor * 14
                },
                Rotation {
                    origin.x: 410
                    origin.y: 512
                    angle: (1.0 - root._enterLeft) * -18.0 - root._hoverFactor * 5.0 - root._clickSplit * 8.0
                }
            ]

            ShapePath {
                fillColor: root.color
                fillRule: ShapePath.OddEvenFill
                strokeColor: "transparent"
                strokeWidth: -1

                PathSvg {
                    path: "M 344.00 317.95 C 332.24 318.26, 324.04 319.70, 313.00 323.35 C 307.54 325.15, 303.00 327.59, 298.00 330.40 C 293.53 332.91, 289.09 335.49, 285.00 338.63 C 270.55 349.73, 259.55 368.00, 254.00 385.00 C 251.67 392.15, 249.51 399.47, 248.66 407.00 C 247.73 415.22, 248.02 423.76, 248.16 432.00 C 248.33 441.68, 247.72 451.34, 247.72 461.00 C 247.72 464.68, 248.18 468.31, 248.16 472.00 C 248.06 489.35, 247.61 506.66, 247.68 524.00 C 247.70 530.66, 248.35 537.33, 248.30 544.00 C 248.13 565.96, 247.52 588.03, 248.12 610.00 C 248.39 620.00, 247.52 630.16, 249.74 640.00 C 255.65 666.24, 271.71 688.27, 297.00 698.72 C 305.26 702.13, 312.95 704.73, 322.00 705.43 C 334.33 706.38, 348.71 704.54, 360.00 699.36 C 364.32 697.38, 368.02 694.31, 372.00 691.75 C 375.11 689.76, 378.22 688.04, 381.00 685.53 C 384.76 682.15, 387.79 678.04, 390.78 674.00 C 400.74 660.56, 405.32 644.69, 406.27 628.00 C 406.97 615.71, 406.11 603.31, 406.53 591.00 C 406.66 587.18, 406.79 579.58, 410.00 576.85 C 413.55 573.83, 418.58 574.99, 422.00 577.60 C 427.18 581.55, 431.14 586.99, 436.00 591.29 C 442.29 596.85, 449.52 601.60, 457.00 605.31 C 488.31 620.84, 527.68 611.40, 549.89 585.00 C 551.28 583.35, 552.96 581.77, 554.19 580.00 C 569.97 557.22, 572.58 527.55, 562.28 502.00 C 560.84 498.43, 558.65 495.27, 556.67 492.00 C 554.61 488.61, 552.76 485.12, 550.27 482.00 C 544.88 475.24, 538.34 469.28, 532.00 463.48 C 530.19 461.82, 528.75 459.82, 527.00 458.10 C 523.50 454.67, 519.75 451.49, 516.29 448.00 C 510.58 442.23, 504.94 436.38, 499.00 430.84 C 497.58 429.52, 495.92 428.39, 494.57 427.00 C 493.35 425.74, 492.42 424.29, 491.24 423.00 C 487.45 418.87, 482.95 415.26, 479.00 411.29 C 472.02 404.25, 465.12 397.09, 458.00 390.20 C 454.41 386.73, 450.45 383.58, 446.93 380.00 C 444.04 377.07, 441.42 373.92, 438.53 371.00 C 431.49 363.91, 424.05 357.27, 417.00 350.21 C 412.68 345.87, 408.15 341.13, 403.00 337.72 C 385.26 325.99, 365.75 317.37, 344.00 317.95 Z"
                }
            }
        }

        Shape {
            id: rightGlyph

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: Math.max(0.0, Math.min(1.0, root._enterRightOpacity))
            transformOrigin: Item.Center
            scale: 0.62 + 0.38 * root._enterRight

            transform: [
                Translate {
                    x: (-root._centerX + 512) + (1.0 - root._enterRight) * 190 + root._hoverFactor * 28 + root._clickSplit * 58
                    y: (-root._centerY + 512) - (1.0 - root._enterRight) * 58 + root._hoverFactor * 14
                },
                Rotation {
                    origin.x: 648
                    origin.y: 512
                    angle: (1.0 - root._enterRight) * 18.0 + root._hoverFactor * 5.0 + root._clickSplit * 8.0
                }
            ]

            ShapePath {
                fillColor: root.color
                fillRule: ShapePath.OddEvenFill
                strokeColor: "transparent"
                strokeWidth: -1

                PathSvg {
                    path: "M 623.00 317.94 C 607.14 318.93, 590.93 326.34, 579.00 336.87 C 572.51 342.59, 566.99 349.54, 561.00 355.77 C 554.22 362.83, 547.28 369.47, 541.04 377.00 C 538.31 380.29, 534.66 382.78, 531.84 386.00 C 524.49 394.38, 520.71 405.16, 524.56 416.00 C 528.33 426.60, 537.43 432.70, 545.00 440.45 C 569.10 465.11, 592.31 478.64, 593.48 517.00 C 593.91 530.97, 593.45 545.02, 593.43 559.00 C 593.38 591.33, 593.39 623.67, 593.47 656.00 C 593.51 670.83, 591.11 689.12, 605.00 698.64 C 608.78 701.22, 612.52 703.24, 617.00 704.36 C 620.92 705.33, 624.96 705.70, 629.00 705.54 C 645.93 704.89, 659.01 696.86, 668.48 683.00 C 674.01 674.92, 676.98 664.85, 686.00 659.68 C 693.91 655.15, 703.55 655.44, 712.00 652.27 C 730.51 645.31, 744.61 631.31, 747.37 611.00 C 748.13 605.46, 748.15 599.54, 747.37 594.00 C 746.19 585.70, 742.93 576.32, 745.75 568.00 C 748.96 558.55, 760.36 551.15, 766.00 542.64 C 773.29 531.64, 775.37 517.99, 774.01 505.00 C 772.83 493.72, 767.63 483.53, 760.32 475.00 C 754.80 468.55, 746.24 463.07, 744.85 454.00 C 743.66 446.29, 746.46 438.56, 747.33 431.00 C 748.38 421.84, 748.54 411.73, 745.13 403.00 C 744.29 400.85, 742.89 399.02, 741.82 397.00 C 739.97 393.53, 738.24 390.03, 735.64 387.00 C 729.35 379.67, 716.25 372.15, 707.00 369.76 C 700.05 367.97, 692.19 367.52, 686.00 363.51 C 676.22 357.17, 673.07 345.59, 666.10 337.00 C 655.54 324.00, 639.72 316.90, 623.00 317.94 Z"
                }
            }
        }
    }

    Behavior on _hoverFactor {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // One-shot snap-together reveal with unified lock-in pulse
    SequentialAnimation {
        id: entranceAnim

        ParallelAnimation {
            MatusAnim {
                type: MatusAnim.FastEffects
                target: root
                property: "_enterLeftOpacity"
                from: 0.0
                to: 1.0
            }

            MatusAnim {
                type: MatusAnim.SlowSpatial
                target: root
                property: "_enterLeft"
                from: 0.0
                to: 1.0
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: MatusMotion.durationShort2
                }

                ParallelAnimation {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                        target: root
                        property: "_enterRightOpacity"
                        from: 0.0
                        to: 1.0
                    }

                    MatusAnim {
                        type: MatusAnim.SlowSpatial
                        target: root
                        property: "_enterRight"
                        from: 0.0
                        to: 1.0
                    }
                }
            }
        }

        // Tactile lock-in pop right as the two halves unite
        MatusAnim {
            type: MatusAnim.FastSpatial
            target: root
            property: "_snapPulse"
            to: 1.08
        }

        MatusAnim {
            type: MatusAnim.DefaultSpatial
            target: root
            property: "_snapPulse"
            to: 1.0
        }
    }

    // One-shot playful bounce on click
    SequentialAnimation {
        id: clickBounceAnim

        ParallelAnimation {
            MatusAnim {
                type: MatusAnim.FastSpatial
                target: root
                property: "_clickSplit"
                to: 1.0
            }

            MatusAnim {
                type: MatusAnim.FastSpatial
                target: root
                property: "_clickScale"
                to: 1.07
            }
        }

        ParallelAnimation {
            MatusAnim {
                type: MatusAnim.DefaultSpatial
                target: root
                property: "_clickSplit"
                to: 0.0
            }

            MatusAnim {
                type: MatusAnim.DefaultSpatial
                target: root
                property: "_clickScale"
                to: 1.0
            }
        }
    }

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            MatusSoundService.playUi("ui-click")
            root.playBounce()
            root.clicked()
        }
    }
}

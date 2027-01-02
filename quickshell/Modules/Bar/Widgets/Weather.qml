import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar

MouseArea {
    id: root

    property string weatherStyle: MatusConfig.bar.widgets.weather.style
    property string iconSide: MatusConfig.bar.widgets.weather.iconSide
    property bool interactive: true
    property bool showIcon: true
    property int orientation: 0
    property color groupOnColor: Theming.surfaceOn
    // Vertical strips unit letter to fit narrow bar
    readonly property string tempNumber: MatusWeatherService.loading ? "..." : MatusWeatherService.temperature.replace(/[CF]$/, "")
    property alias slotStartRadius: ripple.slotStartRadius
    property alias slotEndRadius: ripple.slotEndRadius

    enabled: root.interactive
    hoverEnabled: root.interactive
    cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    clip: widthAnim.running || heightAnim.running
    implicitWidth: loader.implicitWidth
    implicitHeight: loader.implicitHeight
    width: implicitWidth
    height: implicitHeight

    onPressed: function (mouse) {
        if (root.interactive)
            ripple.triggerRipple(mouse.x, mouse.y)
    }
    onClicked: {
        if (root.interactive) {
            MatusSoundService.playUi("ui-click")
            MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["weather", root])
        }
    }

    Behavior on implicitWidth {
        MatusAnim {
            id: widthAnim

            type: MatusAnim.Standard
        }
    }

    Behavior on implicitHeight {
        MatusAnim {
            id: heightAnim

            type: MatusAnim.Standard
        }
    }

    MatusSlotRipple {
        id: ripple

        anchors.fill: parent
        vertical: root.orientation === BarGeometry.Orientation.Vertical
        visible: root.interactive
    }

    Loader {
        id: loader

        sourceComponent: root.orientation === BarGeometry.Orientation.Vertical ? (root.weatherStyle === "simple" ? colForm : colMaterialForm) : (root.weatherStyle === "simple" ? textForm : materialForm)
    }

    // Vertical simple form: icon above or below temperature, suffix stripped
    Component {
        id: colForm

        Item {
            id: colRoot

            readonly property bool iconBottom: root.iconSide === "right"
            readonly property int vPad: Math.round(10 * Theming.paddingMultiplier)

            implicitWidth: Theming.barPillHeight
            implicitHeight: colLayout.implicitHeight + vPad * 2
            width: implicitWidth
            height: implicitHeight

            GridLayout {
                id: colLayout

                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.vPad
                columns: 1
                rowSpacing: root.showIcon ? Theming.spacingSm : 0

                MatusIcon {
                    Layout.row: colRoot.iconBottom ? 1 : 0
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.showIcon
                    text: MatusWeatherService.iconName
                    color: Theming.primary
                    font.pixelSize: Theming.iconSize
                }

                MatusText {
                    Layout.row: root.showIcon && colRoot.iconBottom ? 0 : (root.showIcon ? 1 : 0)
                    Layout.alignment: Qt.AlignHCenter
                    // Shift right so digits optically center against narrow degree glyph
                    Layout.leftMargin: Math.round(2 * Theming.paddingMultiplier)
                    horizontalAlignment: Text.AlignHCenter
                    text: root.tempNumber
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }
            }
        }
    }

    // Vertical material form
    Component {
        id: colMaterialForm

        Item {
            id: colMaterialRoot

            readonly property bool iconRight: root.iconSide === "right"
            readonly property int hoverShape: {
                const icon = MatusWeatherService.iconName
                if (icon === "clear_day")
                    return MaterialShape.Shape.Sunny
                if (icon === "partly_cloudy_day" || icon === "cloud" || icon === "foggy")
                    return MaterialShape.Shape.Cookie6Sided
                return MaterialShape.Shape.Circle
            }
            readonly property int padTop: Math.round((iconRight ? 10 : 4) * Theming.paddingMultiplier)
            readonly property int padBottom: Math.round((iconRight ? 4 : 10) * Theming.paddingMultiplier)

            implicitWidth: Theming.barPillHeight
            implicitHeight: colMatLayout.implicitHeight + padTop + padBottom
            width: implicitWidth
            height: implicitHeight

            GridLayout {
                id: colMatLayout

                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.padTop
                columns: 1
                rowSpacing: root.showIcon ? Theming.spacingSm : 0

                MaterialShape {
                    Layout.row: colMaterialRoot.iconRight ? 1 : 0
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.showIcon
                    implicitWidth: colWeatherIcon.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(26 * Theming.paddingMultiplier)
                    shape: root.containsMouse ? colMaterialRoot.hoverShape : MaterialShape.Shape.Pill
                    color: Theming.primary
                    animationDuration: MatusMotion.durationSlowEffects
                    scale: root.containsMouse ? 1.06 : 1

                    Behavior on scale {
                        MatusAnim {
                            type: MatusAnim.SlowEffects
                        }
                    }

                    MatusIcon {
                        id: colWeatherIcon

                        anchors.fill: parent
                        fill: 1
                        text: MatusWeatherService.iconName
                        color: Theming.primaryOn
                        font.pixelSize: Theming.iconSizeSm
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                MatusText {
                    id: colTempText

                    Layout.row: root.showIcon && colMaterialRoot.iconRight ? 0 : (root.showIcon ? 1 : 0)
                    Layout.alignment: Qt.AlignHCenter
                    // Shift right so digits optically center against narrow degree glyph
                    Layout.leftMargin: Math.round(2 * Theming.paddingMultiplier)
                    horizontalAlignment: Text.AlignHCenter
                    text: root.tempNumber
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }
            }

            PopAnim {
                id: colTempPop

                delayBase: 40
                target: colTempText
            }

            HoverCascade {
                pops: [colTempPop]
            }
        }
    }

    // Horizontal material form
    Component {
        id: materialForm

        Item {
            id: materialRoot

            readonly property bool iconRight: root.iconSide === "right"
            readonly property int hoverShape: {
                const icon = MatusWeatherService.iconName
                if (icon === "clear_day")
                    return MaterialShape.Shape.Sunny
                if (icon === "partly_cloudy_day" || icon === "cloud" || icon === "foggy")
                    return MaterialShape.Shape.Cookie6Sided
                return MaterialShape.Shape.Circle
            }
            readonly property int padLeft: Math.round((iconRight ? 10 : 4) * Theming.paddingMultiplier)
            readonly property int padRight: Math.round((iconRight ? 4 : 10) * Theming.paddingMultiplier)

            implicitWidth: weatherRow.implicitWidth + padLeft + padRight
            implicitHeight: Theming.barPillHeight
            width: implicitWidth
            height: implicitHeight

            GridLayout {
                id: weatherRow

                anchors.verticalCenter: parent.verticalCenter
                x: parent.padLeft
                columns: root.showIcon ? 2 : 1
                columnSpacing: Theming.spacingSm

                // Condition-themed icon pill morphing on hover
                MaterialShape {
                    Layout.column: materialRoot.iconRight ? 1 : 0
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    visible: root.showIcon

                    implicitWidth: weatherIcon.implicitWidth + Math.round(12 * Theming.paddingMultiplier)
                    implicitHeight: Math.round(26 * Theming.paddingMultiplier)
                    shape: root.containsMouse ? materialRoot.hoverShape : MaterialShape.Shape.Pill
                    color: Theming.primary
                    animationDuration: MatusMotion.durationSlowEffects
                    scale: root.containsMouse ? 1.06 : 1

                    Behavior on scale {
                        MatusAnim {
                            type: MatusAnim.SlowEffects
                        }
                    }

                    MatusIcon {
                        id: weatherIcon

                        anchors.fill: parent
                        fill: 1
                        text: MatusWeatherService.iconName
                        color: Theming.primaryOn
                        font.pixelSize: Theming.iconSizeSm
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                MatusText {
                    id: tempText

                    Layout.column: root.showIcon ? (materialRoot.iconRight ? 0 : 1) : 0
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

                    text: MatusWeatherService.loading ? "..." : MatusWeatherService.temperature
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }
            }

            // Hover pop — temperature pop on the shared entrance preset
            PopAnim {
                id: tempPop

                delayBase: 40
                target: tempText
            }

            HoverCascade {
                pops: [tempPop]
            }
        }
    }

    // Text form: plain glyph • temperature in primary, matching the clock text form
    Component {
        id: textForm

        Item {
            readonly property bool iconRight: root.iconSide === "right"
            readonly property int hPad: Math.round(10 * Theming.paddingMultiplier)

            implicitWidth: textRow.implicitWidth + hPad * 2
            implicitHeight: Theming.barPillHeight
            width: implicitWidth
            height: implicitHeight

            GridLayout {
                id: textRow

                x: parent.hPad
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: root.showIcon ? 0 : Math.round(1 * Theming.fontMultiplier)
                columns: root.showIcon ? 2 : 1
                columnSpacing: Theming.spacingSm

                MatusIcon {
                    id: textIcon

                    Layout.column: root.iconSide === "right" ? 1 : 0
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    visible: root.showIcon
                    text: MatusWeatherService.iconName
                    color: Theming.primary
                    font.pixelSize: Theming.iconSize
                }

                MatusText {
                    id: tempText

                    Layout.column: root.showIcon ? (root.iconSide === "right" ? 0 : 1) : 0
                    Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    // Shift right so digits optically center against narrow degree glyph
                    Layout.leftMargin: Math.round(2 * Theming.paddingMultiplier)
                    text: MatusWeatherService.loading ? "..." : MatusWeatherService.temperature
                    color: root.groupOnColor
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                }

                // Weather refresh — glyph pops in with the shared entrance preset
                PopAnim {
                    id: refreshPop

                    target: textIcon
                }

                // Hover pop — staggered icon → temperature cascade on the shared preset
                PopAnim {
                    id: tempPop

                    delayBase: 40
                    target: tempText
                }

                HoverCascade {
                    pops: root.showIcon ? [refreshPop, tempPop] : [tempPop]
                }
            }

            Connections {
                function onIconNameChanged() {
                    refreshPop.reset()
                    refreshPop.start()
                }

                target: MatusWeatherService
            }
        }
    }

    // Hover cascade — replays a staggered PopAnim set when the pointer enters
    component HoverCascade: Connections {
        property var pops: []

        function onContainsMouseChanged() {
            if (!root.containsMouse)
                return
            for (let i = 0; i < pops.length; i++) {
                pops[i].reset()
                pops[i].start()
            }
        }

        target: root
    }
}

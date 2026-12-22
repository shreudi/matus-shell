pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components
import qs.Modules.Bar.Popout.Dashboard.Clock

// World clock card synced with MatusWorldClockService (unscaled bases; scales via wrapper renderScale)
BackgroundWidgetRoot {
    id: root

    readonly property real baseWidth: root.cellWidth2
    readonly property real baseHeight: 24 + Math.max(1, root.cities.length) * 60 + Math.max(0, root.cities.length - 1) * 3
    readonly property real cornerRadius: 28
    readonly property var cities: MatusWorldClockService.cities
    readonly property color onSurfaceDim: Theming.withAlpha(root.onSurface, 0.72)
    readonly property bool _showEditButton: !MatusEditMode.active && (cardHover.hovered || editButton.hovered)

    style: MatusConfig.backgroundWidgets.clock.world.style || "material"
    backgroundColorRole: MatusConfig.backgroundWidgets.clock.world.backgroundColor
    accentColorRole: MatusConfig.backgroundWidgets.clock.world.accentColor
    widgetScale: MatusConfig.backgroundWidgets.clock.world.scale ?? 1.0
    marginBaseX: root.baseWidth
    marginBaseY: root.baseHeight

    implicitWidth: root.baseWidth
    implicitHeight: root.baseHeight
    width: implicitWidth
    height: implicitHeight

    MatusServiceRef {
        service: MatusWorldClockService
    }

    HoverHandler {
        id: cardHover
    }

    // Card backdrop matched to shared widget styles
    BackgroundWidgetBackdrop {
        anchors.fill: parent
        widgetRoot: root
        radius: root.cornerRadius
    }

    // Supersampled connected city rows
    MatusSupersampled {
        anchors.fill: parent
        renderScale: root.renderScale

        Column {
            id: listCol

            readonly property real pad: 12 * root.renderScale
            readonly property real rowGap: 3 * root.renderScale
            readonly property int count: Math.max(1, root.cities.length)

            anchors.fill: parent
            anchors.margins: listCol.pad
            spacing: listCol.rowGap

            Repeater {
                model: root.cities

                Rectangle {
                    id: cityRow

                    required property var modelData
                    required property int index

                    readonly property real outerRadius: 18 * root.renderScale
                    readonly property real innerRadius: 6 * root.renderScale
                    readonly property string dayText: MatusWorldClockService.cityDayText(cityRow.modelData.timeZone)
                    readonly property string offsetText: MatusWorldClockService.cityOffsetText(cityRow.modelData.timeZone)
                    readonly property string metaText: dayText !== "" && offsetText !== "" ? dayText + " · " + offsetText : (dayText !== "" ? dayText : offsetText)

                    width: listCol.width
                    height: (listCol.height - listCol.rowGap * (listCol.count - 1)) / listCol.count
                    topLeftRadius: cityRow.index === 0 ? cityRow.outerRadius : cityRow.innerRadius
                    topRightRadius: cityRow.index === 0 ? cityRow.outerRadius : cityRow.innerRadius
                    bottomLeftRadius: cityRow.index === listCol.count - 1 ? cityRow.outerRadius : cityRow.innerRadius
                    bottomRightRadius: cityRow.index === listCol.count - 1 ? cityRow.outerRadius : cityRow.innerRadius
                    color: root.surfaceCardFill

                    // City name and relative day/offset
                    Column {
                        x: 14 * root.renderScale
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        MatusText {
                            size: Math.round(15 * root.renderScale)
                            weight: MatusText.Weight.DemiBold
                            color: root.onSurface
                            text: cityRow.modelData.name
                        }

                        MatusText {
                            visible: cityRow.metaText !== ""
                            size: Math.round(12 * root.renderScale)
                            color: root.onSurfaceDim
                            text: cityRow.metaText
                        }
                    }

                    // Local time in the city's timezone
                    MatusText {
                        anchors.right: parent.right
                        anchors.rightMargin: 14 * root.renderScale
                        anchors.verticalCenter: parent.verticalCenter
                        size: Math.round(24 * root.renderScale)
                        color: cityRow.index === 0 ? root.accentColor : root.onSurface
                        text: MatusWorldClockService.cityShortTimeString(cityRow.modelData.timeZone)
                        axes: ({
                                "wght": 600,
                                "wdth": 100,
                                "ROND": 100
                            })
                        font.features: ({
                                "tnum": 1
                            })
                    }
                }
            }
        }
    }

    // Hover-revealed edit button (opens shared WorldClockModal)
    MatusIconButton {
        id: editButton

        z: 2
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 8
        iconName: "edit"
        restShape: MaterialShape.Shape.Cookie9Sided
        buttonSize: 28
        iconSize: 15
        nudgeY: -1.5
        bgColor: Theming.primaryContainer
        iconColor: Theming.primaryContainerOn
        visible: opacity > 0.01
        enabled: root._showEditButton
        opacity: root._showEditButton ? 1.0 : 0.0
        scale: root._showEditButton ? 1.0 : 0.85
        onClicked: {
            if (worldClockEditorLoader.active && worldClockEditorLoader.item)
                worldClockEditorLoader.item.open()
            else
                worldClockEditorLoader.active = true
        }

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }
    }

    // Lazy-loaded world clock editor modal (internal LazyLoader destroys popup on closeFinished)
    Loader {
        id: worldClockEditorLoader

        active: false

        sourceComponent: WorldClockModal {
            targetScreen: root.Window.window ? root.Window.window.screen : null
        }

        onLoaded: worldClockEditorLoader.item.open()
    }
}

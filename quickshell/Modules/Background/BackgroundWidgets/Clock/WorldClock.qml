pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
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

    property string style: MatusConfig.backgroundWidgets.clock.world.style || "material"
    property string backgroundColorRole: MatusConfig.backgroundWidgets.clock.world.backgroundColor
    property string accentColorRole: MatusConfig.backgroundWidgets.clock.world.accentColor

    readonly property real baseWidth: root.cellWidth2
    readonly property real baseHeight: 24 + Math.max(1, root.cities.length) * 60 + Math.max(0, root.cities.length - 1) * 3
    readonly property real cornerRadius: 28
    readonly property bool isGlass: root.style === "glass"
    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property var cities: MatusWorldClockService.cities
    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width
    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height
    readonly property string wallpaperSource: MatusWallpaperService.stillImageUrl
    readonly property color bgColor: Theming.roleColor(root.backgroundColorRole)
    readonly property color onSurface: root.isMaterial ? Theming.roleOnColor(root.backgroundColorRole) : Theming.surfaceOn
    readonly property color onSurfaceDim: Theming.withAlpha(root.onSurface, 0.72)
    readonly property color accentColor: Theming.roleColor(root.accentColorRole)
    readonly property bool _showEditButton: !MatusEditMode.active && (cardHover.hovered || editButton.hovered)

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

    // Card backdrop matched to Weather/Sun widget styles
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : (root.isGlass ? glassBackdrop : null))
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
                    color: Theming.withAlpha(root.onSurface, 0.08)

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

    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: root.bgColor
        }
    }

    Component {
        id: blurBackdrop

        MatusDitherBlur {
            anchors.fill: parent
            cornerRadius: root.cornerRadius
            canvasX: root.visualCanvasX
            canvasY: root.visualCanvasY
            screenWidth: root.screenWidth
            screenHeight: root.screenHeight
            visualScale: root.effectiveScale
        }
    }

    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.surfaceContainer

            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blur: 1.0
                saturation: 0.25
                brightness: -0.20
                visible: root.wallpaperSource !== ""
                opacity: 0.65
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
            }
        }
    }
}

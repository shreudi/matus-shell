pragma ComponentBehavior: Bound

import "QuickToggleResize.js" as Resize
import QtQuick
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// QuickToggle button chrome wrapping QuickTogglePresentation with surface, color, radius, and input handling.
Item {
    id: root

    property var tileState: null

    // Backward-compatible individual properties
    property string name: tileState ? tileState.name : ""
    property string statusText: tileState ? tileState.statusText : ""
    property real expandedStatusTransparency: 0.3
    property real resizeDirectionX: 0
    property real resizeDirectionY: 1
    property string buttonIcon: tileState ? tileState.icon : "circle"
    property bool toggled: tileState ? tileState.toggled : false
    property bool available: tileState ? tileState.available : true
    property bool hasMenu: tileState ? tileState.hasMenu : false
    property bool centerExpandedIcon: tileState ? tileState.centerExpandedIcon : false
    property var connectedBluetoothDev: null
    property string endpointType: tileState ? tileState.endpointType : ""
    property real settledWidth: 0
    property real settledHeight: 0
    property string heroValue: tileState ? tileState.heroValue : ""
    property string heroUnit: tileState ? tileState.heroUnit : ""
    property real heroLevel: tileState ? tileState.heroLevel : -1
    property bool editMode: false
    property bool isUnused: false
    property bool isDragging: false
    property int effectiveSizeW: 1
    property int effectiveSizeH: 1
    property real baseCellWidth: 98
    property real baseCellHeight: 56
    property real cellSpacing: 6
    property bool nudgeOnHover: true
    property real hoverScale: 1.010
    property real pressScale: 0.98
    property real nudgeY: Math.round(-1 * Theming.paddingMultiplier)

    // Effective normalized TileState contract
    readonly property var effectiveTileState: root.tileState || ({
            "id": "",
            "name": root.name,
            "statusText": root.statusText,
            "icon": root.buttonIcon,
            "toggled": root.toggled,
            "available": root.available,
            "hasMenu": root.hasMenu,
            "centerExpandedIcon": root.centerExpandedIcon,
            "endpointType": root.endpointType,
            "heroValue": root.heroValue,
            "heroUnit": root.heroUnit,
            "heroLevel": root.heroLevel,
            "connecting": false,
            "caption": root.name,
            "title": root.statusText,
            "shapeRest": root.toggled ? "Cookie9Sided" : "Circle",
            "shapeHover": "Cookie12Sided",
            "accentColor": (root.endpointType === "mic") ? Theming.tertiary : Theming.primary,
            "accentContainerColor": (root.endpointType === "mic") ? Theming.tertiaryContainer : Theming.primaryContainer,
            "onAccentContainerColor": (root.endpointType === "mic") ? Theming.tertiaryContainerOn : Theming.primaryContainerOn
        })

    readonly property bool isSquare: root.effectiveSizeW === 0
    readonly property bool isWide: root.effectiveSizeW > 1
    readonly property bool isTall: root.effectiveSizeH > 1
    readonly property bool isTallNarrow: root.effectiveSizeH > root.effectiveSizeW
    readonly property bool isOneByOne: (root.effectiveSizeW === 1 || root.effectiveSizeW === 0) && root.effectiveSizeH === 1

    readonly property real morphWideProgress: Resize.progress(background.width, root.baseCellWidth, root.baseCellWidth * 2 + root.cellSpacing)
    readonly property real morphTallProgress: Resize.progress(background.height, root.baseCellHeight, root.baseCellHeight * 2 + root.cellSpacing)

    // Resolved layout variant for button background matrix
    readonly property string presentationVariant: {
        if (root.isOneByOne)
            return "adaptive"
        if (root.effectiveSizeH === 1) {
            if (root.effectiveSizeW === 2)
                return "banner"
            if (root.effectiveSizeW >= 3)
                return "chip"
        }
        if (root.isSquare || root.effectiveSizeW === 1) {
            if (root.effectiveSizeH >= 3)
                return "spine"
        }
        if (root.effectiveTileState.endpointType !== "" && root.isTall)
            return "metric"
        if (root.effectiveSizeW === 2) {
            if (root.effectiveSizeH >= 3)
                return "poster"
        }
        return "adaptive"
    }

    readonly property real layer2Mix: Math.max(root.effectiveTileState.hasMenu ? root.morphWideProgress : 0, root.morphTallProgress * (1 - root.morphWideProgress))

    readonly property color colBackground: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
    readonly property color colBackgroundHover: Theming.mix(Theming.surfaceOn, root.colBackground, Theming.opacityHover)
    readonly property color colBackgroundActive: Theming.mix(Theming.surfaceOn, root.colBackground, Theming.opacityPress)

    readonly property color colBackgroundToggled: {
        if (root.presentationVariant === "banner" || root.presentationVariant === "spine")
            return (root.effectiveTileState.endpointType === "mic") ? Theming.tertiaryContainer : Theming.primaryContainer
        if (root.presentationVariant === "poster")
            return Theming.primary
        if (root.presentationVariant === "chip")
            return Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
        if (root.presentationVariant === "metric")
            return root.isTallNarrow ? ((root.effectiveTileState.endpointType === "mic") ? Theming.tertiary : Theming.primary) : Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
        return Theming.mix(Theming.primary, Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency), 1 - root.layer2Mix)
    }

    readonly property color colBackgroundToggledHover: Theming.mix(Theming.primaryOn, root.colBackgroundToggled, Theming.opacityHover)
    readonly property color colBackgroundToggledActive: Theming.mix(Theming.primaryOn, root.colBackgroundToggled, Theming.opacityPress)

    readonly property color colText: Theming.transparentize(root.effectiveTileState.toggled ? Theming.mix(Theming.primaryOn, Theming.surfaceVariantOn, 1 - root.layer2Mix) : Theming.surfaceVariantOn, root.effectiveTileState.available ? 0 : 0.7)
    readonly property color colIcon: root.effectiveTileState.toggled ? Theming.primaryOn : Theming.mix(root.colText, Theming.surfaceVariantOn, 1 - root.morphWideProgress)

    readonly property real fullRadius: Math.min(background.width, background.height) / 2
    readonly property real squareMorphProgress: Resize.progress(background.width, root.baseCellHeight, root.baseCellWidth)
    readonly property real tallTargetRadius: (root.effectiveSizeW <= 1) ? root.fullRadius : root.scaled(Theming.radiusLg)
    readonly property real buttonRadius: background.width < root.baseCellWidth ? (root.effectiveTileState.toggled ? Resize.mix(root.fullRadius, root.scaled(Theming.radiusLg), root.squareMorphProgress) : Resize.mix(root.scaled(Theming.radiusLg), root.fullRadius, root.squareMorphProgress)) : Math.min(root.fullRadius, Resize.mix(root.effectiveTileState.toggled && !root.isTall ? root.scaled(Theming.radiusLg) : root.fullRadius, root.tallTargetRadius, root.morphTallProgress))
    readonly property real buttonRadiusPressed: (root.effectiveSizeW <= 1 && root.isTall) ? Math.max(root.scaled(Theming.radiusLg), root.fullRadius - root.scaled(6)) : (root.isSquare ? (root.effectiveTileState.toggled ? root.fullRadius : root.scaled(Theming.radiusSm)) : root.scaled(Theming.radiusSm))

    readonly property real radius: background.isPressed ? root.buttonRadiusPressed : root.buttonRadius
    readonly property bool isHovered: interaction.containsMouse

    signal clicked
    signal openMenu
    signal iconClicked

    function scaled(value) {
        const reference = 56
        const factor = root.baseCellHeight > 0 ? Math.max(1, Math.pow(root.baseCellHeight / reference, 0.65)) : 1
        return Math.round(value * factor)
    }

    anchors.fill: parent

    // Pressable visual surface
    Rectangle {
        id: background

        property bool isPressed: false

        anchors.fill: parent
        z: (root.isHovered || background.isPressed) ? 2 : 0
        radius: background.isPressed ? root.buttonRadiusPressed : root.buttonRadius
        color: root.effectiveTileState.toggled ? (background.isPressed ? root.colBackgroundToggledActive : root.isHovered ? root.colBackgroundToggledHover : root.colBackgroundToggled) : (background.isPressed ? root.colBackgroundActive : root.isHovered ? root.colBackgroundHover : root.colBackground)
        border.width: 1
        border.color: Theming.withAlpha(Theming.surfaceVariantOn, root.editMode ? 0.35 : 0.0)
        scale: (root.nudgeOnHover && !root.isDragging && !root.editMode && (root.effectiveTileState.available || root.editMode)) ? (background.isPressed ? root.pressScale : (root.isHovered ? root.hoverScale : 1.0)) : 1.0
        transformOrigin: Item.Center

        transform: Translate {
            y: (root.nudgeOnHover && !root.isDragging && !root.editMode && (root.effectiveTileState.available || root.editMode)) ? (background.isPressed ? Math.round(0.8 * Theming.paddingMultiplier) : (root.isHovered ? root.nudgeY : 0)) : 0

            Behavior on y {
                enabled: !root.isDragging

                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }
        }

        Behavior on scale {
            enabled: !root.isDragging

            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on radius {
            enabled: !root.isDragging

            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        Behavior on border.color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        // Declared first so face hit targets (PowerSpot, DialogArrow) receive clicks before falling through here.
        MouseArea {
            id: interaction

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: root.effectiveTileState.available || root.editMode
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton) {
                    background.isPressed = true
                    pressRipple.triggerRipple(mouse.x, mouse.y)
                }
            }

            onReleased: mouse => {
                if (mouse.button === Qt.LeftButton)
                    background.isPressed = false
            }

            onCanceled: background.isPressed = false

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (root.effectiveTileState.hasMenu) {
                        MatusSoundService.playUi("ui-click")
                        root.openMenu()
                    }
                    return
                }
                // Expanded tiles route surface clicks to dialog sheet; icon circle retains toggle.
                // Audio/mic keep toggle on surface.
                if ((root.isWide || root.isTall) && root.effectiveTileState.hasMenu && root.effectiveTileState.endpointType !== "audio" && root.effectiveTileState.endpointType !== "mic") {
                    MatusSoundService.playUi("ui-click")
                    root.openMenu()
                } else {
                    MatusSoundService.playUi(root.effectiveTileState.toggled ? "ui-toggle-off" : "ui-toggle-on")
                    root.clicked()
                }
            }

            onPressAndHold: mouse => {
                if (mouse.button === Qt.LeftButton && root.effectiveTileState.hasMenu)
                    root.openMenu()
            }
        }

        QuickTogglePresentation {
            anchors.fill: parent
            tileState: root.effectiveTileState
            gridSpan: Qt.size(root.effectiveSizeW, root.effectiveSizeH)
            settledSize: Qt.size(root.settledWidth > 0 ? root.settledWidth : width, root.settledHeight > 0 ? root.settledHeight : height)
            resizeDirection: Qt.vector2d(root.resizeDirectionX, root.resizeDirectionY)
            cornerRadius: background.radius
            baseCellWidth: root.baseCellWidth
            baseCellHeight: root.baseCellHeight
            cellSpacing: root.cellSpacing
            morphWideProgress: root.morphWideProgress
            morphTallProgress: root.morphTallProgress
            colText: root.colText
            colIcon: root.colIcon
            expandedStatusTransparency: root.expandedStatusTransparency
            editMode: root.editMode
            isDragging: root.isDragging

            onToggled: {
                MatusSoundService.playUi(root.effectiveTileState.toggled ? "ui-toggle-off" : "ui-toggle-on")
                root.clicked()
            }
            onMenuRequested: {
                MatusSoundService.playUi("ui-click")
                root.openMenu()
            }
            onIconClicked: {
                MatusSoundService.playUi("ui-click")
                root.iconClicked()
            }
        }

        MatusRipple {
            id: pressRipple

            anchors.fill: parent
            cornerRadius: parent.radius
            rippleColor: root.effectiveTileState.toggled ? Theming.primaryOn : Theming.primary
        }
    }
}

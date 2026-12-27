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
import qs.Modules.Bar

Item {
    id: root

    readonly property int iconSize: Theming.iconSizeLg

    readonly property string resolvedIconPath: {
        const p = MatusConfig.bar.widgets.osIcon.path
        return p.startsWith("~") ? Quickshell.env("HOME") + p.substring(1) : p
    }

    // Pre-rasterized PNGs because source SVGs use filters Qt doesn't support
    readonly property bool isPresetIcon: MatusConfig.bar.widgets.osIcon.mode === "gemini" || MatusConfig.bar.widgets.osIcon.mode === "antigravity"
    readonly property url presetIconSource: {
        if (MatusConfig.bar.widgets.osIcon.mode === "gemini")
            return Qt.resolvedUrl("../../../assets/icons/gemini.png")
        if (MatusConfig.bar.widgets.osIcon.mode === "antigravity")
            return Qt.resolvedUrl("../../../assets/icons/antigravity.png")
        return ""
    }

    readonly property bool hasResolvedIcon: root.isPresetIcon || (MatusConfig.bar.widgets.osIcon.mode === "custom" && MatusConfig.bar.widgets.osIcon.path !== "") || (MatusConfig.bar.widgets.osIcon.mode === "auto" && MatusSystemService.osLogoResolved)

    readonly property bool materialLook: MatusConfig.bar.widgets.osIcon.style === "material"
    readonly property bool selfChrome: root.materialLook
    readonly property bool launcherActive: MatusOverlays.drawersContent ? MatusOverlays.drawersContent.launcherActive : false
    readonly property int padH: Math.round(4 * Theming.paddingMultiplier)
    // Rebound per-section by MatusBarSection on load
    property string groupStyle: MatusConfig.bar.groupStyle
    property color groupOnColor: Theming.surfaceOn
    property int orientation: 0
    property real slotStartRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2
    property real slotEndRadius: orientation === BarGeometry.Orientation.Vertical ? width / 2 : height / 2

    implicitWidth: materialView.visible ? materialView.width : simpleView.implicitWidth
    implicitHeight: materialView.visible ? materialView.height : simpleView.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Simple look
    MouseArea {
        id: simpleView

        readonly property int padH: root.padH
        readonly property bool isPillMode: root.groupStyle === "pills"

        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: visible
        visible: !root.materialLook
        implicitWidth: root.orientation === BarGeometry.Orientation.Vertical ? Theming.barPillHeight : (isPillMode ? Theming.barPillHeight : root.iconSize + padH * 2)
        implicitHeight: root.orientation === BarGeometry.Orientation.Vertical ? (isPillMode ? Theming.barPillHeight : root.iconSize + padH * 2) : Theming.barPillHeight
        width: implicitWidth
        height: implicitHeight

        onPressed: function (mouse) {
            ripple.triggerRipple(mouse.x, mouse.y)
        }
        onClicked: {
            if (MatusOverlays.drawersContent)
                MatusOverlays.drawersContent.toggleLauncher()
        }

        MatusSlotRipple {
            id: ripple

            anchors.fill: parent
            vertical: root.orientation === BarGeometry.Orientation.Vertical
            slotStartRadius: root.slotStartRadius
            slotEndRadius: root.slotEndRadius
        }

        Item {
            width: root.iconSize
            height: root.iconSize
            anchors.centerIn: parent

            // Auto mode: distro icon tinted to theme color.
            Item {
                id: tintedIcon

                anchors.fill: parent
                visible: MatusConfig.bar.widgets.osIcon.mode === "auto" && MatusSystemService.osLogoResolved

                IconImage {
                    anchors.fill: parent
                    source: MatusSystemService.osLogo
                    layer.enabled: true
                    layer.effect: OsIconTint {
                        tint: root.groupOnColor
                    }
                }
            }

            // Preset & custom mode: full-color image, optionally tinted to theme color.
            Image {
                id: customImage

                anchors.fill: parent
                visible: root.isPresetIcon || (MatusConfig.bar.widgets.osIcon.mode === "custom" && MatusConfig.bar.widgets.osIcon.path !== "")
                source: root.isPresetIcon ? root.presetIconSource : root.resolvedIconPath
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                layer.enabled: MatusConfig.bar.widgets.osIcon.tint
                layer.effect: OsIconTint {
                    tint: root.groupOnColor
                }
            }

            // Fallback: Material Symbol glyph when auto has no icon or custom has no path.
            MatusIcon {
                anchors.fill: parent
                visible: !tintedIcon.visible && !customImage.visible
                text: "dvr"
                color: root.groupOnColor
                font.pixelSize: root.iconSize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // Material look: circle chip with cookie button inside
    Item {
        id: materialView

        readonly property bool grouped: root.groupStyle === "segmented"
        readonly property int chipSize: Math.round(MatusConfig.bar.iconButtonSize * Theming.paddingMultiplier)
        readonly property color chipColor: root.launcherActive ? Theming.primaryContainer : Theming.primary
        readonly property color cookieColor: root.launcherActive ? Theming.primaryContainerOn : Theming.primaryOn
        readonly property color iconTint: grouped ? Theming.primary : chipColor

        visible: root.materialLook
        enabled: visible
        width: root.orientation === BarGeometry.Orientation.Vertical ? (grouped ? Theming.barPillHeight : chipSize) : chipSize
        height: root.orientation === BarGeometry.Orientation.Vertical ? chipSize : (grouped ? Theming.barPillHeight : chipSize)

        // Circle chip
        Rectangle {
            anchors.centerIn: parent
            width: parent.chipSize
            height: width
            radius: width / 2
            visible: !parent.grouped
            color: parent.chipColor

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        // Cookie button riding the chip
        MatusIconButton {
            id: cookieButton

            anchors.centerIn: parent
            active: root.launcherActive
            iconName: ""
            buttonSize: Math.round(materialView.chipSize * 0.80 / 2) * 2
            iconSize: Theming.fontSizeNormal
            restShape: MaterialShape.Shape.Cookie9Sided
            morphShape: MaterialShape.Shape.Clover4Leaf
            engage: MatusIconButton.Engage.Leap
            leapOnActiveHover: false
            flat: materialView.grouped
            bgColor: materialView.cookieColor
            hoverColor: materialView.cookieColor
            rippleColor: materialView.chipColor
            topLeftRadius: root.slotStartRadius
            bottomLeftRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotEndRadius : root.slotStartRadius
            topRightRadius: root.orientation === BarGeometry.Orientation.Vertical ? root.slotStartRadius : root.slotEndRadius
            bottomRightRadius: root.slotEndRadius
            width: root.orientation === BarGeometry.Orientation.Vertical ? (materialView.grouped ? Theming.barPillHeight : buttonSize) : buttonSize
            height: root.orientation === BarGeometry.Orientation.Vertical ? buttonSize : (materialView.grouped ? Theming.barPillHeight : buttonSize)
            onClicked: {
                if (MatusOverlays.drawersContent)
                    MatusOverlays.drawersContent.toggleLauncher()
            }

            // Use IconImage — image://icon must not run through async Image
            IconImage {
                anchors.centerIn: parent
                width: Math.round(materialView.chipSize * 0.46 / 2) * 2
                height: width
                visible: MatusConfig.bar.widgets.osIcon.mode === "auto" && MatusSystemService.osLogoResolved
                source: MatusSystemService.osLogo
                layer.enabled: true
                layer.effect: OsIconTint {
                    tint: materialView.iconTint
                }
                z: 2
            }

            // Preset & custom: full-color image knocked out in the chip color
            Image {
                anchors.centerIn: parent
                width: Math.round(materialView.chipSize * 0.46 / 2) * 2
                height: width
                visible: root.isPresetIcon || (MatusConfig.bar.widgets.osIcon.mode === "custom" && MatusConfig.bar.widgets.osIcon.path !== "")
                source: root.isPresetIcon ? root.presetIconSource : root.resolvedIconPath
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                sourceSize: Qt.size(width * 2, height * 2)
                layer.enabled: true
                layer.effect: OsIconTint {
                    tint: materialView.iconTint
                }
                z: 2
            }

            // Fallback glyph when auto has no icon or custom has no path.
            MatusIcon {
                anchors.fill: parent
                visible: !root.hasResolvedIcon
                text: "dvr"
                color: materialView.iconTint
                font.pixelSize: Math.round(materialView.chipSize * 0.46 / 2) * 2
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                z: 2
            }
        }
    }

    // Colorization preserves internal luminance detail unlike an alpha mask
    component OsIconTint: MultiEffect {
        property color tint: Theming.primary

        colorization: 1.0
        colorizationColor: tint
        brightness: 0.5
    }
}

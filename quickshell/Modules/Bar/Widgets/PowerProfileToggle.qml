pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Bar
import qs.Modules.Bar.Components

MatusBarPillWidget {
    id: root

    readonly property bool isMaterial: MatusConfig.bar.widgets.powerProfile.style === "material"
    readonly property bool batteryOnly: MatusConfig.bar.widgets.powerProfile.batteryOnly
    readonly property bool hasBattery: MatusBatteryService.isPresent
    readonly property bool hasProfile: root.profileIcon !== ""
    readonly property bool showBattery: true
    readonly property bool showProfile: root.hasProfile && !root.batteryOnly
    readonly property bool profileOnly: !root.showBattery && root.showProfile
    readonly property bool batteryIconOnly: !root.showProfile && (!root.hasBattery || (!root.isMaterial && !MatusConfig.bar.widgets.powerProfile.showPercentage))
    readonly property bool soloIcon: root.profileOnly || root.batteryIconOnly
    readonly property bool _verticalSoloIcon: root.orientation === BarGeometry.Orientation.Vertical && root.soloIcon

    readonly property string profileIcon: {
        if (!MatusPowerProfileService.available)
            return ""

        const p = MatusPowerProfileService.activeProfile
        if (p === "power-saver")
            return "energy_savings_leaf"

        if (p === "performance")
            return "rocket_launch"

        return "airwave"
    }
    readonly property color profileIconColor: MatusPowerProfileService.available ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
    readonly property color profileChipBg: MatusPowerProfileService.available ? Theming.withAlpha(Theming.primary, 0.14) : "transparent"
    readonly property color batteryIconColor: {
        if (!MatusBatteryService.isPresent)
            return Theming.primary

        if (MatusBatteryService.percentage < 20 && !MatusBatteryService.isCharging)
            return Theming.error

        return Theming.primary
    }

    readonly property real _batteryBodyWidth: Math.round(32 * Theming.paddingMultiplier)
    readonly property real _batteryBodyHeight: Math.round(18 * Theming.paddingMultiplier)
    readonly property real _soloPad: Math.max(0, Math.round((Theming.barPillHeight - root.contentWidth) / 2))

    padLeft: root.soloIcon ? root._soloPad : Math.round((root.showProfile && root.isMaterial ? 4 : 10) * Theming.paddingMultiplier)
    padRight: root.soloIcon ? root._soloPad : Math.round((root.isMaterial && root.hasBattery ? (root.showProfile ? 4 : 6) : 10) * Theming.paddingMultiplier)
    padTop: root._verticalSoloIcon ? 0 : (root.orientation === BarGeometry.Orientation.Vertical ? (!root.showProfile ? Math.round(6 * Theming.paddingMultiplier) : root.padLeft) : 0)
    padBottom: root._verticalSoloIcon ? 0 : (root.orientation === BarGeometry.Orientation.Vertical ? (!root.showProfile ? Math.round(6 * Theming.paddingMultiplier) : root.padRight) : 0)
    spacing: Theming.spacingSm
    visible: root.showBattery || root.showProfile
    onClicked: {
        if (MatusConfig.bar.widgets.powerProfile.clickAction === "dashboard")
            MatusOverlays.requestOverlay("dashboard", "toggleWithView", ["battery", root])
        else
            MatusOverlays.requestOverlay("powerProfile", "toggleWithAnchor", [root])
    }

    // Profile indicator — left side (top in vertical), style-switchable chip or bare glyph
    Loader {
        active: root.showProfile
        visible: active
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

        sourceComponent: root.isMaterial ? materialProfile : simpleProfile
    }

    // Battery indicator — right side (bottom in vertical), capsule gauge or Android glyph
    Loader {
        active: root.showBattery
        visible: active
        Layout.alignment: root.orientation === BarGeometry.Orientation.Vertical ? Qt.AlignHCenter : Qt.AlignVCenter

        sourceComponent: (root.isMaterial && MatusBatteryService.isPresent) ? materialBattery : simpleBattery
    }

    // Simple battery indicator
    Component {
        id: simpleBattery

        GridLayout {
            readonly property bool _isVertical: root.orientation === BarGeometry.Orientation.Vertical
            readonly property string _verticalGlyph: {
                if (!MatusBatteryService.isPresent)
                    return "cable"
                if (MatusBatteryService.isCharging)
                    return "bolt"
                if (MatusBatteryService.isFull || MatusBatteryService.percentage >= 98)
                    return "battery_full"
                return "battery_" + Math.max(0, Math.min(6, Math.floor(MatusBatteryService.percentage * 7 / 100))) + "_bar"
            }
            readonly property string _glyph: _isVertical ? _verticalGlyph : MatusBatteryService.levelGlyph
            readonly property bool _isAndroidGlyph: !_isVertical && MatusBatteryService.levelGlyph.startsWith("battery_android")

            columns: _isVertical ? 1 : -1
            rows: _isVertical ? -1 : 1
            columnSpacing: _isAndroidGlyph ? Theming.spacingXs : Theming.spacingSm
            rowSpacing: Theming.spacingXs

            MatusIcon {
                Layout.alignment: parent._isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
                Layout.preferredWidth: root._verticalSoloIcon ? Theming.barPillHeight : -1
                Layout.preferredHeight: root._verticalSoloIcon ? Theming.barPillHeight : -1
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: parent._isAndroidGlyph ? Theming.iconSizeXl : Theming.iconSize
                text: parent._glyph
                color: MatusBatteryService.isPresent && (MatusBatteryService.isCharging || MatusBatteryService.percentage < 20) ? root.batteryIconColor : root.groupOnColor

                Behavior on color {
                    MatusBarColorAnimation {}
                }
            }

            MatusText {
                visible: MatusConfig.bar.widgets.powerProfile.showPercentage && MatusBatteryService.isPresent
                Layout.alignment: parent._isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
                // Optical centering: nudge digits slightly down to align with the horizontal battery glyph
                Layout.topMargin: parent._isAndroidGlyph && !parent._isVertical ? Math.round(1 * Theming.paddingMultiplier) : 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                text: parent._isVertical ? String(MatusBatteryService.percentage) : (MatusBatteryService.percentage + "%")
                color: root.groupOnColor
                size: parent._isVertical ? Theming.fontSizeSmaller : Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                features: ({
                        "tnum": 1
                    })
            }
        }
    }

    // Material battery capsule
    Component {
        id: materialBattery

        Rectangle {
            readonly property bool _isVertical: root.orientation === BarGeometry.Orientation.Vertical
            readonly property bool _wrapped: root.showProfile
            readonly property real _chipSize: Math.round(26 * Theming.paddingMultiplier)
            readonly property real _innerPad: _wrapped ? Math.round(6 * Theming.paddingMultiplier) : 0

            implicitWidth: _isVertical ? (_wrapped ? _chipSize : batteryCapsule.implicitWidth) : (batteryCapsule.implicitWidth + _innerPad * 2)
            implicitHeight: _isVertical ? (batteryCapsule.implicitHeight + _innerPad * 2) : (_wrapped ? _chipSize : batteryCapsule.implicitHeight)
            radius: Math.min(width, height) / 2
            color: _wrapped ? root.profileChipBg : "transparent"

            MatusBatteryCapsule {
                id: batteryCapsule

                anchors.centerIn: parent
                percentage: MatusBatteryService.percentage
                isCharging: MatusBatteryService.isCharging
                showPercentage: MatusConfig.bar.widgets.powerProfile.showPercentage
                orientation: root.orientation
                bodyWidth: root._batteryBodyWidth
                bodyHeight: parent._wrapped ? Math.round(16 * Theming.paddingMultiplier) : root._batteryBodyHeight
                fillColor: root.batteryIconColor
            }
        }
    }

    // Simple profile: bare glyph riding the group chrome
    Component {
        id: simpleProfile

        Item {
            // Keep full pill-height footprint in profile-only mode
            implicitWidth: root.profileOnly ? Theming.barPillHeight : Theming.iconSizeMd
            implicitHeight: root.profileOnly ? Theming.barPillHeight : Theming.iconSizeMd

            MatusIcon {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Theming.iconSize
                text: root.profileIcon
                color: MatusPowerProfileService.available ? root.groupOnColor : Theming.withAlpha(root.groupOnColor, Theming.opacityHint)

                Behavior on color {
                    MatusBarColorAnimation {}
                }
            }
        }
    }

    // Material profile chip (shape morphs with active profile)
    Component {
        id: materialProfile

        MaterialShape {
            id: chip

            property bool solo: root.profileOnly
            readonly property real chipSize: solo ? Theming.barPillHeight : Math.round(26 * Theming.paddingMultiplier)

            implicitWidth: chipSize
            implicitHeight: chipSize
            shape: {
                if (chip.solo)
                    return MaterialShape.Shape.Circle

                const p = MatusPowerProfileService.activeProfile
                if (p === "power-saver")
                    return MaterialShape.Shape.Cookie6Sided

                if (p === "performance")
                    return MaterialShape.Shape.Cookie12Sided

                return MaterialShape.Shape.Circle
            }
            color: chip.solo ? "transparent" : root.profileChipBg
            animationDuration: MatusMotion.durationSlowEffects
            scale: root.hovered ? 1.06 : 1

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.SlowEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: chip.solo ? Theming.iconSize : Theming.iconSizeSm
                text: root.profileIcon
                color: MatusPowerProfileService.available ? root.groupOnColor : Theming.withAlpha(root.groupOnColor, Theming.opacityHint)

                Behavior on color {
                    MatusBarColorAnimation {}
                }
            }
        }
    }
}

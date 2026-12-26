pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

Rectangle {
    id: root

    property var tone: null

    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property string _shellStatus: MatusAboutService.shellInfo.status || MatusAboutService.statusUnknown
    readonly property string _dotsStatus: MatusAboutService.dotsInfo.found ? (MatusAboutService.dotsInfo.status || MatusAboutService.statusUnknown) : ""
    readonly property bool _hasShellUpdate: root._shellStatus === MatusAboutService.statusOutdated
    readonly property bool _hasDotsUpdate: Boolean(MatusAboutService.dotsInfo.found) && root._dotsStatus === MatusAboutService.statusOutdated
    readonly property bool _hasUpdate: root._hasShellUpdate || root._hasDotsUpdate
    readonly property bool _shellUnknown: root._shellStatus !== MatusAboutService.statusUpToDate && root._shellStatus !== MatusAboutService.statusOutdated
    readonly property bool _dotsUnknown: Boolean(MatusAboutService.dotsInfo.found) && root._dotsStatus !== MatusAboutService.statusUpToDate && root._dotsStatus !== MatusAboutService.statusOutdated
    readonly property bool _hasUnknown: MatusAboutService.checkedRemote && (root._shellUnknown || root._dotsUnknown)
    readonly property bool _allUnknown: MatusAboutService.checkedRemote && root._shellUnknown && (!MatusAboutService.dotsInfo.found || root._dotsUnknown)
    readonly property bool _emblemHovered: logoMark.hovered || emblemArea.containsMouse

    readonly property string _versionText: {
        const s = MatusAboutService.shellInfo
        if (s.packageVersion)
            return s.packageVersion
        if (s.localCommit)
            return s.localCommit.slice(0, 7) + (s.dirty ? " (dirty)" : "")
        if (MatusAboutService.matusVersion)
            return MatusAboutService.matusVersion
        return "dev"
    }
    readonly property string _installMethodText: MatusAboutService.shellInfo.installMethod || ""
    readonly property string _statusLabel: {
        if (MatusAboutService.checkingRemote)
            return "Checking for updates…"
        if (!MatusAboutService.checkedRemote)
            return "Not checked yet"
        if (root._hasUpdate)
            return "Update available"
        if (root._allUnknown)
            return "Unable to check updates"
        if (root._hasUnknown)
            return "Partially checked"
        return "Up to date"
    }
    readonly property string _statusMeta: {
        if (MatusAboutService.updateError !== "")
            return MatusAboutService.updateError
        if (MatusAboutService.checkingRemote)
            return "Querying origin"
        if (MatusAboutService.lastCheckedText !== "")
            return "Checked " + MatusAboutService.lastCheckedText
        return "Check remote status"
    }
    readonly property string _statusIcon: {
        if (MatusAboutService.checkingRemote)
            return "sync"
        if (!MatusAboutService.checkedRemote)
            return "schedule"
        if (root._hasUpdate)
            return "upgrade"
        if (root._hasUnknown)
            return "cloud_off"
        return "check_circle"
    }
    readonly property real _progressValue: {
        if (MatusAboutService.checkingRemote || !MatusAboutService.checkedRemote || root._allUnknown)
            return 0.0
        let total = 1
        let ok = root._shellStatus === MatusAboutService.statusUpToDate ? 1 : 0
        if (MatusAboutService.dotsInfo.found) {
            total += 1
            if (root._dotsStatus === MatusAboutService.statusUpToDate)
                ok += 1
        }
        return ok / total
    }

    property real _revealHaloScale: 0.45
    property real _revealHaloRot: -95.0
    property real _revealHaloOpacity: 0.0
    property real _revealSealScale: 0.35
    property real _revealSealRot: 120.0
    property real _revealWatermarkRot: -45.0
    property real _emblemClickBump: 0.0

    function _playReveal(): void {
        root._revealHaloScale = 0.45
        root._revealHaloRot = -95.0
        root._revealHaloOpacity = 0.0
        root._revealSealScale = 0.35
        root._revealSealRot = 120.0
        root._revealWatermarkRot = -45.0
        emblemRevealAnim.restart()
        logoMark.playReveal()
    }

    implicitHeight: heroColumn.implicitHeight + Math.round(56 * Theming.paddingMultiplier)
    radius: Math.round(28 * Theming.radiusMultiplier)
    color: root.effTone.row

    Component.onCompleted: {
        if (root.visible)
            root._playReveal()
    }

    onVisibleChanged: {
        if (root.visible)
            root._playReveal()
    }

    // Rounded clip container keeps only the watermark out of the interactive subtree FBO
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        // Subtle background watermark echo in the lower-right corner
        MaterialShape {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(-60 * Theming.paddingMultiplier)
            anchors.bottomMargin: Math.round(-66 * Theming.paddingMultiplier)
            implicitSize: Math.round(220 * Theming.paddingMultiplier)
            shape: MaterialShape.Shape.SoftBurst
            color: Theming.withAlpha(root.effTone.acc, 0.045)
            rotation: root._revealWatermarkRot + (root._emblemHovered ? 16 : 0)

            Behavior on rotation {
                enabled: !emblemRevealAnim.running

                MatusAnim {
                    type: MatusAnim.SlowSpatial
                }
            }
        }
    }

    // One-shot coordinated reveal: counter-spinning MaterialShapes locked in sync with logo snap
    ParallelAnimation {
        id: emblemRevealAnim

        MatusAnim {
            type: MatusAnim.FastEffects
            target: root
            property: "_revealHaloOpacity"
            from: 0.0
            to: 1.0
        }

        MatusAnim {
            type: MatusAnim.SlowSpatial
            target: root
            property: "_revealHaloScale"
            from: 0.45
            to: 1.0
        }

        MatusAnim {
            type: MatusAnim.SlowSpatial
            target: root
            property: "_revealHaloRot"
            from: -95.0
            to: 0.0
        }

        MatusAnim {
            type: MatusAnim.SlowSpatial
            target: root
            property: "_revealSealScale"
            from: 0.35
            to: 1.0
        }

        MatusAnim {
            type: MatusAnim.SlowSpatial
            target: root
            property: "_revealSealRot"
            from: 120.0
            to: 0.0
        }

        MatusAnim {
            type: MatusAnim.SlowSpatial
            target: root
            property: "_revealWatermarkRot"
            from: -45.0
            to: 0.0
        }
    }

    // One-shot emblem pop synced with logo click
    SequentialAnimation {
        id: emblemBumpAnim

        MatusAnim {
            type: MatusAnim.FastSpatial
            target: root
            property: "_emblemClickBump"
            to: 1.0
        }

        MatusAnim {
            type: MatusAnim.DefaultSpatial
            target: root
            property: "_emblemClickBump"
            to: 0.0
        }
    }

    ColumnLayout {
        id: heroColumn

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Math.round(28 * Theming.paddingMultiplier)
        anchors.rightMargin: Math.round(28 * Theming.paddingMultiplier)
        spacing: Math.round(14 * Theming.spacingMultiplier)

        // Large centered layered MaterialShape emblem + animated Matus logo
        Item {
            id: emblemContainer

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(192 * Theming.paddingMultiplier)
            Layout.preferredHeight: Math.round(192 * Theming.paddingMultiplier)

            // Outer airy expressive petal halo
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(192 * Theming.paddingMultiplier)
                shape: MaterialShape.Shape.VerySunny
                color: Theming.withAlpha(root.effTone.acc, root._emblemHovered ? 0.16 : 0.1)
                opacity: root._revealHaloOpacity
                scale: root._revealHaloScale * (1.0 + (root._emblemHovered ? 0.04 : 0.0) + root._emblemClickBump * 0.07)
                rotation: 15 + root._revealHaloRot + (root._emblemHovered ? -18 : 0) + root._emblemClickBump * -12

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                Behavior on scale {
                    enabled: !emblemRevealAnim.running

                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on rotation {
                    enabled: !emblemRevealAnim.running

                    MatusAnim {
                        type: MatusAnim.SlowSpatial
                    }
                }
            }

            // Inner tonal chapter seal (Cookie9Sided → SoftBurst on hover)
            MaterialShape {
                anchors.centerIn: parent
                implicitSize: Math.round(152 * Theming.paddingMultiplier)
                shape: root._emblemHovered ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Cookie9Sided
                color: root.effTone.bg
                opacity: root._revealHaloOpacity
                scale: root._revealSealScale * (1.0 + (root._emblemHovered ? 0.05 : 0.0) + root._emblemClickBump * 0.08)
                rotation: root._revealSealRot + (root._emblemHovered ? 16 : 0) + root._emblemClickBump * 16

                Behavior on scale {
                    enabled: !emblemRevealAnim.running

                    MatusAnim {
                        type: MatusAnim.FastSpatial
                    }
                }

                Behavior on rotation {
                    enabled: !emblemRevealAnim.running

                    MatusAnim {
                        type: MatusAnim.DefaultSpatial
                    }
                }
            }

            // Hover/click catch area for the emblem ring outside the logo glyphs
            MouseArea {
                id: emblemArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    MatusSoundService.playUi("ui-click")
                    emblemBumpAnim.restart()
                    logoMark.playBounce()
                }
            }

            // Large interactive two-path Matus logo centered cleanly inside the seal
            MatusLogoAnimated {
                id: logoMark

                anchors.centerIn: parent
                width: Math.round(104 * Theming.paddingMultiplier)
                height: Math.round(77 * Theming.paddingMultiplier)
                autoReveal: false
                color: root.effTone.acc
                onClicked: emblemBumpAnim.restart()
            }
        }

        // Large centered title & unified version pill
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            spacing: Math.round(10 * Theming.spacingMultiplier)

            MatusText {
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: "Matus"
                size: Math.round(48 * Theming.fontMultiplier)
                weight: MatusText.Weight.DemiBold
                font.letterSpacing: -1.0
                color: root.effTone.on
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitHeight: Math.round(30 * Theming.paddingMultiplier)
                implicitWidth: versionRow.implicitWidth + Math.round(24 * Theming.paddingMultiplier)
                radius: implicitHeight / 2
                color: root.effTone.well

                RowLayout {
                    id: versionRow

                    anchors.centerIn: parent
                    spacing: Math.round(7 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: "tag"
                        font.pixelSize: Math.round(14 * Theming.fontMultiplier)
                        color: root.effTone.acc
                    }

                    MatusText {
                        text: root._versionText
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.Medium
                        font.family: Theming.fontFamilyMono
                        color: root.effTone.on
                    }

                    MatusText {
                        visible: root._installMethodText !== ""
                        text: "•"
                        size: Theming.fontSizeSmallie
                        color: root.effTone.onVariant
                        opacity: Theming.opacityHint
                    }

                    MatusText {
                        visible: root._installMethodText !== ""
                        text: root._installMethodText
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.Medium
                        color: root.effTone.onVariant
                    }
                }
            }
        }

        // Modern M3E update status strip housing the progress line + status/timestamp row
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: Math.round(420 * Theming.paddingMultiplier)
            Layout.topMargin: Math.round(4 * Theming.spacingMultiplier)
            implicitHeight: statusStripCol.implicitHeight + Math.round(24 * Theming.paddingMultiplier)
            radius: Math.round(18 * Theming.radiusMultiplier)
            color: root.effTone.well

            ColumnLayout {
                id: statusStripCol

                anchors.fill: parent
                anchors.leftMargin: Math.round(16 * Theming.paddingMultiplier)
                anchors.rightMargin: Math.round(16 * Theming.paddingMultiplier)
                anchors.topMargin: Math.round(12 * Theming.paddingMultiplier)
                anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
                spacing: Math.round(10 * Theming.spacingMultiplier)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theming.spacingMultiplier)

                    MatusIcon {
                        text: root._statusIcon
                        fill: MatusAboutService.checkedRemote ? 1 : 0
                        font.pixelSize: Math.round(16 * Theming.fontMultiplier)
                        color: (MatusAboutService.checkingRemote || (MatusAboutService.checkedRemote && !root._hasUnknown) || root._hasUpdate) ? root.effTone.acc : root.effTone.onVariant
                    }

                    MatusText {
                        text: root._statusLabel
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.DemiBold
                        color: (!MatusAboutService.checkingRemote && root._hasUpdate) ? root.effTone.acc : root.effTone.on
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    MatusText {
                        text: root._statusMeta
                        size: Theming.fontSizeSmallest
                        color: MatusAboutService.updateError !== "" ? Theming.error : root.effTone.onVariant
                        elide: Text.ElideRight
                        Layout.maximumWidth: Math.round(220 * Theming.paddingMultiplier)
                    }
                }

                // Determinate M3E progress line with indeterminate sweep while checking
                Item {
                    id: progressTrack

                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(7 * Theming.paddingMultiplier)
                    clip: true

                    MatusProgressIndicator {
                        anchors.fill: parent
                        progress: root._progressValue
                        progressColor: root.effTone.acc
                        trackColor: Theming.withAlpha(root.effTone.on, 0.14)
                        thickness: parent.height
                        showStopIndicator: !MatusAboutService.checkingRemote && (!MatusAboutService.checkedRemote || root._hasUpdate || root._hasUnknown)
                        gapSize: Math.round(4 * Theming.paddingMultiplier)
                        animate: true
                        animationDuration: MatusMotion.durationMedium2
                    }

                    Rectangle {
                        id: indeterminateBar

                        property real phase: 0.0

                        visible: MatusAboutService.checkingRemote
                        y: 0
                        height: parent.height
                        width: Math.max(Math.round(52 * Theming.paddingMultiplier), parent.width * 0.34)
                        radius: height / 2
                        color: root.effTone.acc
                        x: -width + phase * (parent.width + width)

                        SequentialAnimation on phase {
                            running: MatusAboutService.checkingRemote && root.visible
                            loops: Animation.Infinite

                            MatusAnim {
                                type: MatusAnim.SlowEffects
                                from: 0.0
                                to: 1.0
                            }
                        }
                    }
                }
            }
        }

        // Centered action buttons with accent shifting to Update when outdated (stable order)
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(2 * Theming.spacingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            MatusButton {
                size: MatusButton.Size.M
                tone: root.effTone
                restRadius: Math.round(20 * Theming.radiusMultiplier)
                enabled: !MatusAboutService.checkingRemote
                iconName: "refresh"
                text: MatusAboutService.checkingRemote ? "Checking…" : "Check for updates"
                customColor: root._hasUpdate ? root.effTone.well : root.effTone.acc
                customTextColor: root._hasUpdate ? root.effTone.on : root.effTone.accOn
                onClicked: MatusAboutService.checkForUpdates()
            }

            MatusButton {
                size: MatusButton.Size.M
                tone: root.effTone
                restRadius: Math.round(20 * Theming.radiusMultiplier)
                iconName: "upgrade"
                text: "Update"
                customColor: root._hasUpdate ? root.effTone.acc : root.effTone.well
                customTextColor: root._hasUpdate ? root.effTone.accOn : root.effTone.on
                onClicked: MatusAboutService.runUpdate()
            }

            MatusButton {
                size: MatusButton.Size.M
                tone: root.effTone
                restRadius: Math.round(20 * Theming.radiusMultiplier)
                active: MatusAboutService.copied
                iconName: MatusAboutService.copied ? "check" : "content_copy"
                text: MatusAboutService.copied ? "Copied!" : "Copy info"
                customColor: MatusAboutService.copied ? root.effTone.pill : root.effTone.well
                customTextColor: MatusAboutService.copied ? root.effTone.pillOn : root.effTone.on
                onClicked: MatusAboutService.copySystemInfo()
            }
        }
    }
}

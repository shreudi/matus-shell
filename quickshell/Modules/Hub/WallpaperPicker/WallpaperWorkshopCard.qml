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

Item {
    id: root

    required property var modelData
    required property int index

    property real cascadeT: 1.0
    property var tone: null
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    readonly property string _itemId: modelData && modelData.id ? String(modelData.id) : ""
    readonly property string _itemTitle: modelData && modelData.title ? modelData.title : _itemId
    readonly property string _itemPreview: modelData && modelData.preview_url ? modelData.preview_url : ""
    readonly property string _metaLine: {
        if (!modelData)
            return ""
        var parts = []
        var size = MatusWallpaperService.formatFileSize(modelData.file_size)
        if (size.length > 0)
            parts.push(size)
        var subs = MatusWallpaperService.formatSubCount(modelData.subscriptions)
        if (subs.length > 0)
            parts.push(subs + " subscribed")
        return parts.join(" \u00b7 ")
    }
    readonly property bool _isSubscribed: Boolean(MatusWallpaperService.weSubscribed[_itemId])
    readonly property bool _isInstalled: Boolean(MatusWallpaperService.weItemMap[_itemId])
    readonly property var _download: MatusWallpaperService.weDownloads[_itemId] || null
    readonly property bool _isBusy: _download && (_download.status === "downloading" || _download.status === "unsubscribing")
    readonly property bool _isFailed: _download && _download.status === "error"

    opacity: root.cascadeT
    scale: root.cascadeT
    transform: Translate {
        y: (1.0 - root.cascadeT) * Math.round(17 * Theming.paddingMultiplier)
    }

    Rectangle {
        id: wsThumb

        anchors.fill: parent
        radius: Theming.radiusMd
        color: root.effTone.well
        opacity: root._isFailed ? Theming.opacityDisabled : 1.0
        scale: root.cascadeT > 0.99 ? (wsCardClickArea.pressed ? 0.98 : (wsThumbHover.hovered ? 1.02 : 1.0)) : 1.0
        z: wsThumbHover.hovered ? 1 : 0

        Behavior on scale {
            MatusAnim {
                type: MatusAnim.FastSpatial
            }
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: wsThumb.radius
            color: "transparent"

            Image {
                id: wsThumbImg

                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                visible: status === Image.Ready
                source: root._itemPreview
                sourceSize.width: MatusWallpaperService.thumbDecodeSize
                sourceSize.height: MatusWallpaperService.thumbDecodeSize
            }

            MatusIcon {
                anchors.centerIn: parent
                text: wsThumbImg.status === Image.Error ? "broken_image" : "image"
                color: root.effTone.onVariant
                font.pixelSize: Theming.iconSizeLg
                visible: wsThumbImg.status === Image.Error || root._itemPreview.length === 0
            }

            MaterialLoadingIndicator {
                anchors.centerIn: parent
                implicitSize: Math.min(wsThumb.width, wsThumb.height) - Theming.spacingMd
                loading: root._itemPreview.length > 0 && wsThumbImg.status === Image.Loading
                visible: loading
            }

            // Bottom info bar: title + meta
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                implicitHeight: wsInfoCol.implicitHeight + 2 * Theming.spacingSm
                color: Theming.withAlpha(root.effTone.pill, MatusConfig.appearance.layerTransparency)

                ColumnLayout {
                    id: wsInfoCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theming.spacingSm
                    spacing: 0

                    MatusText {
                        Layout.fillWidth: true
                        text: root._itemTitle
                        elide: Text.ElideRight
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                        color: root.effTone.pillOn
                    }

                    MatusText {
                        Layout.fillWidth: true
                        visible: root._metaLine.length > 0
                        text: root._metaLine
                        elide: Text.ElideRight
                        size: Theming.fontSizeSmaller
                        color: root.effTone.onVariant
                    }
                }
            }

            // Hover highlight overlay
            Rectangle {
                anchors.fill: parent
                color: Theming.surfaceOn
                opacity: wsThumbHover.hovered && !root._isBusy ? Theming.opacityHover : 0.0
                visible: opacity > 0

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        // Full-card hover sink (gotchas §14)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            z: 0
        }

        // Click to apply (only for installed wallpapers when not downloading)
        MouseArea {
            id: wsCardClickArea

            anchors.fill: parent
            hoverEnabled: true
            enabled: root._isInstalled && !root._isBusy
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                MatusSoundService.playUi("ui-nav")
                var installed = MatusWallpaperService.weItemMap[root._itemId]
                if (installed && installed.path) {
                    MatusLogger.log("Wp", "Applying installed workshop wallpaper: " + installed.path)
                    MatusWallpaperService.applyWallpaper(installed.path, true)
                }
            }
        }

        // Installed badge (top-right)
        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Theming.spacingSm
            width: Math.round(Theming.iconCircleSize * 0.75)
            height: width
            radius: width / 2
            color: root.effTone.acc
            visible: root._isInstalled
            z: 2

            MatusIcon {
                anchors.centerIn: parent
                text: "check"
                color: root.effTone.accOn
                font.pixelSize: Theming.iconSizeSm
            }
        }

        // Subscribed badge (top-left)
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: Theming.spacingSm
            width: Math.round(Theming.iconCircleSize * 0.6)
            height: width
            radius: width / 2
            color: Theming.withAlpha(root.effTone.acc, Theming.opacityNearFull)
            visible: root._isSubscribed && !root._isInstalled
            z: 2

            MatusIcon {
                anchors.centerIn: parent
                text: "cloud_done"
                color: root.effTone.accOn
                font.pixelSize: Theming.iconSizeSm
            }
        }

        // Downloading / busy overlay
        Rectangle {
            id: wsBusyOverlay

            anchors.fill: parent
            radius: wsThumb.radius
            color: Theming.withAlpha(Theming.surface, Theming.opacitySecondary)
            visible: root._isBusy
            z: 3

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Theming.spacingSm

                MatusCircularProgress {
                    Layout.alignment: Qt.AlignHCenter
                    type: MatusCircularProgress.Type.Wavy
                    size: Theming.progressSize
                    thickness: Theming.progressThickness
                    value: root._download ? root._download.progress : 0
                    indicatorColor: root.effTone.acc
                    trackColor: Theming.withAlpha(root.effTone.acc, Theming.opacityScrim)
                    showStopIndicator: false
                    animated: true

                    contentItem: Component {
                        MatusText {
                            text: {
                                if (!root._download)
                                    return ""
                                if (root._download.status === "unsubscribing")
                                    return "..."
                                return Math.round((root._download.progress || 0) * 100)
                            }
                            color: Theming.surfaceOn
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                MatusText {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (!root._download)
                            return ""
                        if (root._download.status === "unsubscribing")
                            return "Unsubscribing..."
                        return root._download.message || "Downloading..."
                    }
                    color: Theming.surfaceOn
                    size: Theming.fontSizeSmaller
                    weight: MatusText.Weight.Medium
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        // Action buttons row on hover
        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theming.rowHeightSlim + Theming.spacingSm
            spacing: Theming.spacingSm
            opacity: wsThumbHover.hovered && !root._isBusy ? 1.0 : 0.0
            visible: opacity > 0
            z: 2

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusButton {
                visible: !root._isBusy && !root._isFailed && MatusWallpaperService.steamConnected
                iconName: root._isSubscribed ? "cloud_off" : "cloud_download"
                text: root._isSubscribed ? "Unsubscribe" : "Subscribe"
                customColor: root._isSubscribed ? root.effTone.pill : root.effTone.acc
                customTextColor: root._isSubscribed ? root.effTone.pillOn : root.effTone.accOn
                onClicked: {
                    if (root._isSubscribed) {
                        MatusLogger.log("Wp", "Unsubscribe clicked for workshop item " + root._itemId)
                        MatusWallpaperService.unsubscribeWorkshop(root._itemId)
                    } else {
                        MatusLogger.log("Wp", "Subscribe clicked for workshop item " + root._itemId)
                        MatusWallpaperService.subscribeWorkshop(root._itemId)
                    }
                }
            }

            MatusButton {
                visible: root._isInstalled && !root._isBusy
                iconName: "wallpaper"
                text: "Apply"
                customColor: root.effTone.acc
                customTextColor: root.effTone.accOn
                onClicked: {
                    var installed = MatusWallpaperService.weItemMap[root._itemId]
                    if (installed && installed.path) {
                        MatusLogger.log("Wp", "Apply clicked for workshop item " + root._itemId + " (" + installed.path + ")")
                        MatusWallpaperService.applyWallpaper(installed.path, true)
                    }
                }
            }

            MatusButton {
                visible: root._isFailed && !root._isBusy
                iconName: "error"
                text: root._download && root._download.message ? root._download.message : "Failed"
                customColor: Theming.errorContainer
                customTextColor: Theming.errorContainerOn
                onClicked: {
                    MatusLogger.log("Wp", "Retry download clicked: " + root._itemId)
                    MatusWallpaperService.subscribeWorkshop(root._itemId)
                }
            }
        }

        HoverHandler {
            id: wsThumbHover

            cursorShape: root._isInstalled && !root._isBusy ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
    }
}

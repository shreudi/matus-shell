pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

Item {
    id: root

    property int activeProvider: WallpaperPickerTypes.Provider.Local
    property int weMode: WallpaperPickerTypes.WeMode.Installed
    property string typedQuery: ""
    property bool searchEnabled: true
    property int activeSort: 0 // Default newest
    property int activeCategory: 0
    property bool canUnsubscribe: false
    property var tone: null
    property bool sortPopupOpen: false
    property bool folderPopupOpen: false
    readonly property var effTone: tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")

    property bool _sortEverOpened: false
    property bool _folderEverOpened: false
    readonly property var _shapePool: [MaterialShape.Shape.Cookie4Sided, MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Cookie7Sided, MaterialShape.Shape.Cookie9Sided, MaterialShape.Shape.Cookie12Sided, MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.Clover8Leaf, MaterialShape.Shape.SoftBurst, MaterialShape.Shape.Sunny, MaterialShape.Shape.Flower, MaterialShape.Shape.Gem, MaterialShape.Shape.Puffy]
    property var _buttonShapes: [MaterialShape.Shape.Cookie6Sided, MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.SoftBurst, MaterialShape.Shape.Cookie9Sided, MaterialShape.Shape.Cookie7Sided, MaterialShape.Shape.Flower]

    signal randomRequested
    signal refreshRequested
    signal folderPickRequested
    signal queryChanged(string newQuery)
    signal querySubmitted
    signal queryCleared
    signal sortSelected(int sortIdx)
    signal categorySelected(int catIdx)
    signal pageRequested(int page)
    signal unsubscribeRequested

    function _closePopups(): void {
        root.sortPopupOpen = false
        root.folderPopupOpen = false
    }

    function _pickRandomShapes(): void {
        const pool = _shapePool.slice()
        for (let i = pool.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1))
            const tmp = pool[i]
            pool[i] = pool[j]
            pool[j] = tmp
        }
        _buttonShapes = pool.slice(0, 6)
    }

    implicitWidth: pillHost.implicitWidth
    implicitHeight: pillHost.implicitHeight + Theming.spacingLg

    onTypedQueryChanged: {
        if (searchField.text !== root.typedQuery)
            searchField.text = root.typedQuery
    }

    Component.onCompleted: _pickRandomShapes()

    // Sort popup menu anchored above the floating bar (lazy-init on first open)
    Loader {
        id: sortPopupLoader

        anchors.bottom: pillHost.top
        anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
        anchors.horizontalCenter: pillHost.horizontalCenter
        z: 20
        active: root._sortEverOpened
        enabled: root.sortPopupOpen
        visible: opacity > 0.01
        opacity: root.sortPopupOpen ? 1.0 : 0.0
        scale: root.sortPopupOpen ? 1.0 : 0.95
        sourceComponent: WallpaperSortPopup {
            tone: root.effTone
            activeProvider: root.activeProvider
            weMode: root.weMode
            activeSort: root.activeSort
            activeCategory: root.activeCategory
            onSortSelected: function (index) {
                root.sortSelected(index)
            }
            onCategorySelected: function (index) {
                root.categorySelected(index)
            }
            onCloseRequested: root.sortPopupOpen = false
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

    // Folder popup menu anchored above the floating bar (lazy-init on first open)
    Loader {
        id: folderPopupLoader

        anchors.bottom: pillHost.top
        anchors.bottomMargin: Math.round(12 * Theming.paddingMultiplier)
        anchors.horizontalCenter: pillHost.horizontalCenter
        z: 20
        active: root._folderEverOpened
        enabled: root.folderPopupOpen
        visible: opacity > 0.01
        opacity: root.folderPopupOpen ? 1.0 : 0.0
        scale: root.folderPopupOpen ? 1.0 : 0.95
        sourceComponent: WallpaperFolderPopup {
            tone: root.effTone
            onAddFolderRequested: root.folderPickRequested()
            onRemoveFolderRequested: MatusWallpaperService.removeDirectory(MatusWallpaperService.selectedDirectoryIndex)
            onCloseRequested: root.folderPopupOpen = false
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

    // Dismiss open popups on clicks over empty floating-bar areas or disabled controls
    MouseArea {
        anchors.fill: parent
        z: 14
        visible: root.sortPopupOpen || root.folderPopupOpen
        onClicked: root._closePopups()
    }

    // Inert unified silhouette (bottom strip + concaved dock) with decoupled shadow (gotchas §23)
    Item {
        id: connectedBgLayer

        anchors.fill: parent
        z: 14
        layer.enabled: root.visible && MatusConfig.appearance.shadowsEnabled
        layer.smooth: true

        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
        }

        MatusConcavedRect {
            id: bottomStrip

            readonly property real _cornerSize: Theming.radiusLg

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theming.spacingLg + _cornerSize
            color: root.effTone.bg
            bodyX: 0
            bodyY: _cornerSize
            bodyWidth: width
            bodyHeight: Theming.spacingLg
            fillets: _cornerSize <= 0 ? [] : [
                {
                    "x": 0,
                    "y": 0,
                    "size": _cornerSize,
                    "corner": MatusConcavedRect.CornerEnum.BottomLeft
                },
                {
                    "x": width - _cornerSize,
                    "y": 0,
                    "size": _cornerSize,
                    "corner": MatusConcavedRect.CornerEnum.BottomRight
                }
            ]

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }

        MatusConcavedRect {
            id: pillBg

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theming.spacingLg
            width: pillHost.implicitWidth
            height: pillHost.implicitHeight
            color: root.effTone.bg
            bodyX: pillHost._filletSize
            bodyY: 0
            bodyWidth: pillHost._bodyWidth
            bodyHeight: pillHost._bodyHeight
            topLeftRadius: Theming.radiusLg
            topRightRadius: Theming.radiusLg
            bottomLeftRadius: 0
            bottomRightRadius: 0
            fillets: pillHost._filletSize <= 0 ? [] : [
                {
                    "x": 0,
                    "y": height - pillHost._filletSize,
                    "size": pillHost._filletSize,
                    "corner": MatusConcavedRect.CornerEnum.BottomRight
                },
                {
                    "x": width - pillHost._filletSize,
                    "y": height - pillHost._filletSize,
                    "size": pillHost._filletSize,
                    "corner": MatusConcavedRect.CornerEnum.BottomLeft
                }
            ]

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    // Interactive dock controls (kept outside shadow FBO)
    Item {
        id: pillHost

        readonly property int _padH: Math.round(14 * Theming.paddingMultiplier)
        readonly property real _filletSize: Theming.bulgeSizeSm
        readonly property real _bodyWidth: barRow.implicitWidth + _padH * 2
        readonly property real _bodyHeight: Math.round(54 * Theming.paddingMultiplier)

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theming.spacingLg
        implicitWidth: _bodyWidth + _filletSize * 2
        implicitHeight: _bodyHeight
        z: 15

        RowLayout {
            id: barRow

            anchors.centerIn: parent
            height: parent.height
            spacing: Theming.spacingSm

            // 1. Folder button (Local provider)
            BarIconButton {
                id: folderBtn

                barTone: root.effTone
                visible: root.activeProvider === WallpaperPickerTypes.Provider.Local
                activeState: root.folderPopupOpen
                iconName: "folder_open"
                morphShape: root._buttonShapes[0]
                onClicked: {
                    root._folderEverOpened = true
                    root.folderPopupOpen = !root.folderPopupOpen
                    root.sortPopupOpen = false
                    if (root.folderPopupOpen && !searchField.fieldFocused)
                        root.forceActiveFocus()
                }
            }

            // 2. Random wallpaper dice button
            BarIconButton {
                id: randomBtn

                barTone: root.effTone
                clickable: MatusConfig.wallpaper.enabled && (root.activeProvider === WallpaperPickerTypes.Provider.Local || (root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine && root.weMode === WallpaperPickerTypes.WeMode.Installed && !MatusConfig.wallpaper.parallaxEnabled))
                opacity: clickable ? 1.0 : Theming.opacityDisabled
                iconName: "casino"
                morphShape: root._buttonShapes[1]
                onClicked: {
                    root._closePopups()
                    root.randomRequested()
                }
            }

            // 3. Refresh button
            BarIconButton {
                id: refreshBtn

                barTone: root.effTone
                iconName: "refresh"
                morphShape: root._buttonShapes[2]
                onClicked: {
                    root._closePopups()
                    root.refreshRequested()
                }
            }

            // 4. Sort & Filter menu button
            BarIconButton {
                id: sortBtn

                barTone: root.effTone
                activeState: root.sortPopupOpen
                clickable: root.activeProvider !== WallpaperPickerTypes.Provider.Wallhaven && !(root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine && MatusConfig.wallpaper.parallaxEnabled)
                opacity: clickable ? 1.0 : Theming.opacityDisabled
                iconName: "filter_list"
                morphShape: root._buttonShapes[3]
                onClicked: {
                    root._sortEverOpened = true
                    root.sortPopupOpen = !root.sortPopupOpen
                    root.folderPopupOpen = false
                    if (root.sortPopupOpen && !searchField.fieldFocused)
                        root.forceActiveFocus()
                }
            }

            // 5. Recessed pill-like search container inside the bottom bar
            Rectangle {
                id: searchPill

                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Theming.spacingXs
                implicitHeight: Theming.rowHeightSlim
                implicitWidth: Math.round(280 * Theming.paddingMultiplier)
                radius: height / 2
                color: root.effTone.well
                opacity: root.searchEnabled ? 1.0 : Theming.opacityDisabled
                enabled: root.searchEnabled

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }

                StyledTextInput {
                    id: searchField

                    anchors.fill: parent
                    iconName: "search"
                    placeholderText: "Search wallpapers"
                    text: root.typedQuery
                    textColor: root.effTone.on
                    tone: root.effTone
                    inputEnabled: root.searchEnabled
                    showUnfocusedBorder: false
                    radius: height / 2
                    rightPadding: clearBtn.visible ? Math.round(40 * Theming.paddingMultiplier) : searchField.horizontalPadding

                    onTextEdited: editedText => root.queryChanged(editedText)
                    onAccepted: {
                        root.queryChanged(text)
                        root.querySubmitted()
                    }
                    onFieldFocusedChanged: {
                        if (fieldFocused)
                            root._closePopups()
                    }

                    Keys.onEscapePressed: function (event) {
                        if (root.sortPopupOpen || root.folderPopupOpen) {
                            root._closePopups()
                        } else {
                            root.queryCleared()
                            root.forceActiveFocus()
                        }
                        event.accepted = true
                    }
                }

                // Clear button
                MatusIconButton {
                    id: clearBtn

                    anchors.right: parent.right
                    anchors.rightMargin: Theming.spacingSm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.typedQuery !== "" && root.searchEnabled
                    iconName: "close"
                    buttonSize: Math.round(30 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    engage: MatusIconButton.Engage.Morph
                    restShape: MaterialShape.Shape.Circle
                    morphShape: MaterialShape.Shape.Circle
                    bgColor: "transparent"
                    hoverColor: root.effTone.pill
                    iconColor: root.effTone.onVariant
                    hoverIconColor: root.effTone.pillOn
                    onClicked: {
                        root._closePopups()
                        root.queryCleared()
                    }
                }

                // Dismiss open popups on search interaction without stealing focus/clicks from StyledTextInput
                MouseArea {
                    anchors.fill: parent
                    z: 10
                    visible: root.sortPopupOpen || root.folderPopupOpen
                    acceptedButtons: Qt.LeftButton
                    propagateComposedEvents: true
                    onPressed: mouse => {
                        root._closePopups()
                        mouse.accepted = false
                    }
                }
            }

            // 6. Unsubscribe button (only in WE Installed mode with Steam connected)
            MatusButton {
                id: unsubBtn

                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Theming.spacingXs
                visible: root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine && root.weMode === WallpaperPickerTypes.WeMode.Installed && MatusWallpaperService.steamConnected && !MatusConfig.wallpaper.parallaxEnabled
                enabled: root.canUnsubscribe
                size: MatusButton.Size.M
                iconName: "cloud_off"
                text: "Unsubscribe"
                customColor: Theming.errorContainer
                customTextColor: Theming.errorContainerOn
                tone: root.effTone
                onClicked: {
                    root._closePopups()
                    root.unsubscribeRequested()
                }
            }

            // 7. Workshop pagination stepper (only in WE Workshop mode when Steam has results)
            MatusStepper {
                id: pageStepper

                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Theming.spacingXs
                visible: root.activeProvider === WallpaperPickerTypes.Provider.WallpaperEngine && root.weMode === WallpaperPickerTypes.WeMode.Workshop && MatusWallpaperService.steamAvailable && (MatusWallpaperService.weSearchResults.length > 0 || MatusWallpaperService.weSearchPage > 1)
                implicitWidth: Math.round(124 * Theming.paddingMultiplier)
                baseHeight: Theming.rowHeightSlim
                from: 1
                to: MatusWallpaperService.weSearchResults.length > 0 ? Math.max(999, MatusWallpaperService.weSearchPage + 1) : MatusWallpaperService.weSearchPage
                stepSize: 1
                enabled: MatusWallpaperService.steamAvailable && !MatusWallpaperService.weSearching
                tone: root.effTone
                onValueModified: function (newValue) {
                    root._closePopups()
                    root.pageRequested(Math.round(newValue))
                }

                Binding {
                    target: pageStepper
                    property: "value"
                    value: MatusWallpaperService.weSearchPage
                }
            }
        }
    }

    component BarIconButton: MatusIconButton {
        id: barBtn

        required property var barTone
        property bool activeState: false

        active: barBtn.activeState
        iconFill: (barBtn.activeState || barBtn.hovered) && barBtn.clickable ? 1.0 : 0.0
        buttonSize: Math.round(40 * Theming.paddingMultiplier)
        iconSize: Theming.iconSizeMd
        engage: MatusIconButton.Engage.Leap
        restShape: MaterialShape.Shape.Circle
        bgColor: barBtn.activeState ? barBtn.barTone.acc : "transparent"
        hoverColor: barBtn.barTone.acc
        iconColor: barBtn.activeState ? barBtn.barTone.accOn : barBtn.barTone.on
        hoverIconColor: barBtn.barTone.accOn
        rippleColor: barBtn.barTone.accOn
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub

// Top header bar with greeting, search pill, and profile avatar
RowLayout {
    id: root

    required property HubState hubState

    readonly property string greeting: {
        const hour = MatusTime.hours
        if (hour >= 5 && hour <= 11)
            return "Good morning"
        if (hour >= 12 && hour <= 17)
            return "Good afternoon"
        return "Good evening"
    }

    implicitHeight: Math.round(80 * Theming.paddingMultiplier)
    spacing: Math.round(24 * Theming.spacingMultiplier)

    Connections {
        function onSearchQueryChanged() {
            if (searchInput.text !== root.hubState.searchQuery)
                searchInput.text = root.hubState.searchQuery
        }

        function onViewModeChanged() {
            if (root.hubState.viewMode === HubState.ViewMode.Search)
                Qt.callLater(() => searchInput.forceActiveFocus())
        }

        target: root.hubState
    }

    // Left: Greeting and Display Title
    Item {
        id: titleArea

        Layout.preferredWidth: Math.round(260 * Theming.paddingMultiplier)
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: Layout.preferredWidth
        implicitHeight: titleCol.implicitHeight

        ColumnLayout {
            id: titleCol

            anchors.fill: parent
            spacing: Math.round(2 * Theming.spacingMultiplier)

            MatusText {
                text: root.greeting
                color: Theming.surfaceVariantOn
                size: Math.round(15 * Theming.fontMultiplier)
                weight: MatusText.Weight.Medium
            }

            MatusText {
                text: "Settings"
                color: Theming.surfaceOn
                size: Math.round(48 * Theming.fontMultiplier)
                weight: MatusText.Weight.Bold
                opacity: titleAreaMouse.pressed ? 0.75 : (titleAreaMouse.containsMouse ? 0.9 : 1.0)

                Behavior on opacity {
                    MatusAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }
        }

        MouseArea {
            id: titleAreaMouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: {
                searchDebounceTimer.stop()
                searchInput.text = ""
                searchInput.focus = false
                root.hubState.openHome()
            }
        }
    }

    // Center: Search Pill
    Rectangle {
        id: searchPill

        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        implicitHeight: Math.round(56 * Theming.paddingMultiplier)
        radius: Math.round(28 * Theming.radiusMultiplier)
        color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(20 * Theming.paddingMultiplier)
            anchors.rightMargin: Math.round(12 * Theming.paddingMultiplier)
            spacing: Math.round(14 * Theming.spacingMultiplier)

            MatusIcon {
                text: "search"
                font.pixelSize: Math.round(22 * Theming.fontMultiplier)
                color: Theming.surfaceVariantOn
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Timer {
                    id: searchDebounceTimer

                    interval: 60
                    repeat: false
                    onTriggered: {
                        var q = searchInput.text.trim()
                        root.hubState.searchQuery = searchInput.text
                        if (q.length > 0) {
                            if (root.hubState.viewMode !== HubState.ViewMode.Search)
                                root.hubState.openSearch(searchInput.text)
                        } else {
                            if (root.hubState.viewMode === HubState.ViewMode.Search)
                                root.hubState.openHome()
                        }
                    }
                }

                TextField {
                    id: searchInput

                    property int _prevLen: 0

                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    background: null
                    font.family: Theming.fontFamily
                    font.pixelSize: Theming.fontSizeNormal
                    font.variableAxes: Theming.fontAxes(Theming.fontSizeNormal, Theming.fontAxisWeight("regular"), Theming.fontRoundForSize(Theming.fontSizeNormal))
                    color: Theming.surfaceOn
                    placeholderText: "Search settings and pages"
                    placeholderTextColor: Theming.surfaceVariantOn
                    clip: true
                    text: root.hubState.searchQuery

                    onTextEdited: {
                        MatusSoundService.playKey(text.length < _prevLen)
                        _prevLen = text.length
                        if (text.trim().length === 0) {
                            searchDebounceTimer.stop()
                            root.hubState.searchQuery = ""
                            if (root.hubState.viewMode === HubState.ViewMode.Search)
                                root.hubState.openHome()
                        } else {
                            searchDebounceTimer.restart()
                        }
                    }

                    Keys.onEscapePressed: {
                        searchDebounceTimer.stop()
                        text = ""
                        _prevLen = 0
                        root.hubState.openHome()
                    }
                }
            }

            MatusIconButton {
                visible: searchInput.text.length > 0
                iconName: "close"
                buttonSize: Math.round(36 * Theming.paddingMultiplier)
                iconSize: Math.round(18 * Theming.fontMultiplier)
                flat: true
                onClicked: {
                    searchDebounceTimer.stop()
                    searchInput.text = ""
                    root.hubState.openHome()
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            acceptedButtons: Qt.LeftButton
            propagateComposedEvents: true
            onPressed: mouse => {
                searchInput.forceActiveFocus()
                mouse.accepted = false
            }
        }
    }

    // Right: Avatar Badge
    Item {
        id: avatarContainer

        Layout.alignment: Qt.AlignVCenter
        implicitWidth: Math.round(52 * Theming.paddingMultiplier)
        implicitHeight: implicitWidth

        ClippingMaterialShape {
            id: avatarShape

            anchors.centerIn: parent
            implicitSize: avatarContainer.implicitWidth
            shape: avatarArea.containsMouse ? MaterialShape.Shape.Cookie9Sided : MaterialShape.Shape.Cookie12Sided
            color: Theming.surfaceContainerHigh
            scale: avatarArea.containsMouse ? 1.05 : 1.0

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Image {
                id: faceImage

                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
                sourceSize.width: Math.round(avatarContainer.implicitWidth * Screen.devicePixelRatio)
                sourceSize.height: Math.round(avatarContainer.implicitWidth * Screen.devicePixelRatio)
                source: MatusFaceService.faceUrl
                cache: false
                visible: status === Image.Ready
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "person"
                font.pixelSize: Math.round(avatarShape.width * 0.42)
                color: Theming.surfaceOn
                visible: faceImage.status !== Image.Ready
            }
        }

        MouseArea {
            id: avatarArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.hubState.openUserAccount()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Rows
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub.Components

// Responsive 3-column cursor theme picker showing 6 themes by default with an "All N" toggle.
MatusConnectedRect {
    id: root

    property var themes: []
    property string activeThemeId: ""
    property bool loading: false

    readonly property var _visibleThemes: {
        const list = root.themes || []
        if (root._expanded || list.length <= 6)
            return list
        const out = []
        for (let i = 0; i < list.length; i++) {
            if (out.length < 6 || list[i].id === root.activeThemeId)
                out.push(list[i])
        }
        return out
    }
    readonly property int _columns: root.width >= Math.round(620 * Theming.paddingMultiplier) ? 3 : (root.width >= Math.round(400 * Theming.paddingMultiplier) ? 2 : 1)
    readonly property real _cellHeight: Math.round(94 * Theming.paddingMultiplier)
    readonly property real _gridContentHeight: Math.ceil(root._visibleThemes.length / Math.max(1, root._columns)) * root._cellHeight

    property bool _expanded: false

    signal themeSelected(string themeId)

    function _fileUrl(path: string): string {
        if (!path)
            return ""
        return "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F")
    }

    implicitHeight: contentCol.implicitHeight + Math.round(32 * Theming.paddingMultiplier)

    ColumnLayout {
        id: contentCol

        anchors.fill: parent
        anchors.margins: Math.round(16 * Theming.paddingMultiplier)
        spacing: Math.round(12 * Theming.spacingMultiplier)

        // Section title and "All N" toggle pill
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(10 * Theming.spacingMultiplier)

            HubIllustratorHeader {
                Layout.fillWidth: true
                icon: "style"
                shape: MaterialShape.Shape.Cookie6Sided
                title: "Theme"
                subtitle: "Apps already open may keep the old one until they restart"
                tone: root.effTone
            }

            MatusButton {
                visible: (root.themes?.length ?? 0) > 6
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                text: root._expanded ? "Show less" : ("All " + (root.themes?.length ?? 0))
                textAlignment: Text.AlignHCenter
                size: MatusButton.Size.XS
                tone: root.effTone
                onClicked: root._expanded = !root._expanded
            }
        }

        // Loading state
        RowLayout {
            visible: root.loading && (root.themes?.length ?? 0) === 0
            Layout.fillWidth: true
            Layout.topMargin: Math.round(4 * Theming.paddingMultiplier)
            Layout.bottomMargin: Math.round(4 * Theming.paddingMultiplier)
            spacing: Math.round(10 * Theming.spacingMultiplier)

            MatusSpinner {
                font.pixelSize: Math.round(20 * Theming.fontMultiplier)
            }

            MatusText {
                text: "Scanning cursor themes…"
                color: root.effTone.onVariant
                size: Math.round(12 * Theming.fontMultiplier)
            }
        }

        // Empty state
        MatusText {
            visible: !root.loading && (root.themes?.length ?? 0) === 0
            Layout.fillWidth: true
            text: "No cursor themes found in standard icon directories."
            color: root.effTone.onVariant
            size: Math.round(12 * Theming.fontMultiplier)
        }

        // Virtualized responsive theme card grid
        GridView {
            id: themeGrid

            visible: root._visibleThemes.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: root._expanded ? Math.min(Math.round(420 * Theming.paddingMultiplier), root._gridContentHeight) : root._gridContentHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: root._expanded && root._gridContentHeight > height
            cellWidth: Math.max(1, Math.floor(width / Math.max(1, root._columns)))
            cellHeight: root._cellHeight
            model: ScriptModel {
                objectProp: "id"
                values: root._visibleThemes
            }
            delegate: Item {
                id: cellHost

                required property var modelData

                width: themeGrid.cellWidth
                height: themeGrid.cellHeight

                Rectangle {
                    id: themeCard

                    readonly property bool selected: cellHost.modelData.id === root.activeThemeId
                    readonly property var _shapes: cellHost.modelData.shapes ?? ({})
                    readonly property var _previewKeys: ["default", "pointer", "text", "wait"]
                    readonly property real _iconPx: Math.round(24 * Theming.paddingMultiplier)

                    anchors.fill: parent
                    anchors.margins: Math.round(4 * Theming.spacingMultiplier)
                    radius: Math.round(16 * Theming.radiusMultiplier)
                    color: themeCard.selected ? root.effTone.acc : (cardArea.containsPress ? Theming.withAlpha(root.effTone.on, Theming.opacityPress) : root.effTone.well)

                    Behavior on color {
                        MatusColorAnim {
                            type: MatusAnim.FastEffects
                        }
                    }

                    // Hover overlay
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: themeCard.selected ? root.effTone.accOn : root.effTone.on
                        opacity: cardArea.containsMouse && !cardArea.containsPress ? Theming.opacityHover : 0

                        Behavior on opacity {
                            MatusAnim {
                                type: MatusAnim.FastEffects
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(12 * Theming.paddingMultiplier)
                        spacing: Math.round(8 * Theming.spacingMultiplier)

                        // 4 preview shapes row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * Theming.spacingMultiplier)

                            Repeater {
                                model: themeCard._previewKeys

                                Item {
                                    required property string modelData
                                    readonly property string _path: themeCard._shapes[modelData] || ""

                                    Layout.preferredWidth: themeCard._iconPx
                                    Layout.preferredHeight: themeCard._iconPx

                                    Image {
                                        anchors.fill: parent
                                        visible: parent._path !== ""
                                        source: root._fileUrl(parent._path)
                                        sourceSize: Qt.size(Math.round(themeCard._iconPx * Screen.devicePixelRatio), Math.round(themeCard._iconPx * Screen.devicePixelRatio))
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        smooth: true
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            // Selected check badge so state is never communicated by color alone
                            MatusIcon {
                                visible: themeCard.selected
                                text: "check_circle"
                                color: root.effTone.accOn
                                font.pixelSize: Math.round(18 * Theming.fontMultiplier)
                            }
                        }

                        // Theme name
                        MatusText {
                            Layout.fillWidth: true
                            text: cellHost.modelData.name || cellHost.modelData.id
                            color: themeCard.selected ? root.effTone.accOn : root.effTone.on
                            size: Math.round(12 * Theming.fontMultiplier)
                            weight: themeCard.selected ? MatusText.Weight.DemiBold : MatusText.Weight.Medium
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!themeCard.selected)
                                root.themeSelected(cellHost.modelData.id)
                        }
                    }
                }
            }

            MatusTrackpadWheel {
                flickable: themeGrid
            }
        }
    }
}

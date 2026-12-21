pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Reusable edit-mode drawer hosting a Hub chapter and its subpages.
Item {
    id: root

    required property string chapterSlug
    property string title: ""
    property string subtitle: ""

    readonly property var _hostWindow: QsWindow.window
    readonly property var _chapter: HubRegistry.chapterBySlug(root.chapterSlug)
    readonly property bool _onSubpage: sectionHubState.currentSubPageSlug !== ""
    readonly property var _subPage: root._onSubpage ? HubRegistry.subPageBySlug(root.chapterSlug, sectionHubState.currentSubPageSlug) : null
    readonly property string _headerTitle: root._subPage ? root._subPage.title : (root.title !== "" ? root.title : (root._chapter?.name ?? ""))
    readonly property string _headerSubtitle: root._subPage ? (root._chapter?.name ?? "") : (root.subtitle !== "" ? root.subtitle : (root._chapter?.desc ?? ""))

    signal openFullSettings(route: string)

    function _replayHeaderPops() {
        headerTitlePop.reset()
        headerSubtitlePop.reset()
        Qt.callLater(headerTitlePop.start)
        Qt.callLater(headerSubtitlePop.start)
    }

    function _attachHubState() {
        if (root._hostWindow && root._hostWindow.hubState !== sectionHubState)
            root._hostWindow.hubState = sectionHubState
    }

    function _detachHubState() {
        if (root._hostWindow && root._hostWindow.hubState === sectionHubState)
            root._hostWindow.hubState = null
    }

    Component.onCompleted: {
        root._attachHubState()
        Qt.callLater(root._replayHeaderPops)
    }

    Component.onDestruction: root._detachHubState()

    on_OnSubpageChanged: root._replayHeaderPops()

    onVisibleChanged: {
        if (visible) {
            root._attachHubState()
            root._replayHeaderPops()
        } else {
            sectionHubState.resetSubPages()
        }
    }

    HubState {
        id: sectionHubState

        viewMode: HubState.ViewMode.Chapter
        currentChapterSlug: root.chapterSlug
    }

    PopAnim {
        id: headerTitlePop

        target: headerTitle
    }

    PopAnim {
        id: headerSubtitlePop

        target: headerSubtitle
        delayBase: 70
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Drawer header: chapter/subpage title, back button on subpages, full-settings shortcut
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theming.spacingSm
            Layout.rightMargin: Theming.spacingSm
            spacing: Math.round(10 * Theming.spacingMultiplier)

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(1 * Theming.spacingMultiplier)

                MatusText {
                    id: headerTitle

                    Layout.fillWidth: true
                    text: root._headerTitle
                    elide: Text.ElideRight
                    size: Theming.fontSizeLarger
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                    opacity: 0.0
                    scale: 0.9
                }

                MatusText {
                    id: headerSubtitle

                    Layout.fillWidth: true
                    text: root._headerSubtitle
                    elide: Text.ElideRight
                    size: Theming.fontSizeSmaller
                    color: Theming.surfaceVariantOn
                    opacity: 0.0
                    scale: 0.9
                }
            }

            MatusIconButton {
                visible: !root._onSubpage
                Layout.alignment: Qt.AlignVCenter
                iconName: "open_in_new"
                buttonSize: Theming.iconCircleSize
                iconSize: Theming.iconSizeSm
                bgColor: Theming.primaryContainer
                iconColor: Theming.primaryContainerOn
                restShape: MaterialShape.Shape.Cookie9Sided
                morphShape: MaterialShape.Shape.Cookie9Sided
                onClicked: root.openFullSettings(root.chapterSlug)
            }

            MatusIconButton {
                visible: root._onSubpage
                Layout.alignment: Qt.AlignVCenter
                iconName: "arrow_back"
                buttonSize: Theming.iconCircleSize
                iconSize: Theming.iconSizeSm
                bgColor: Theming.primaryContainer
                iconColor: Theming.primaryContainerOn
                restShape: MaterialShape.Shape.Cookie9Sided
                morphShape: MaterialShape.Shape.Cookie9Sided
                onClicked: sectionHubState.closeSubPage()
            }
        }

        // Hub chapter page stack reusing the real chapter overview and subpages
        HubStackPage {
            id: stackPage

            Layout.fillWidth: true
            Layout.fillHeight: true
            chapterSlug: root.chapterSlug
            clip: true
        }
    }
}

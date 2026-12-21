pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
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

    function _attachHubState(): void {
        if (root._hostWindow && root._hostWindow.hubState !== sectionHubState)
            root._hostWindow.hubState = sectionHubState
    }

    function _detachHubState(): void {
        if (root._hostWindow && root._hostWindow.hubState === sectionHubState)
            root._hostWindow.hubState = null
    }

    Component.onCompleted: root._attachHubState()

    Component.onDestruction: root._detachHubState()

    onVisibleChanged: {
        if (visible) {
            root._attachHubState()
            drawerHeader.replayPops()
        } else {
            sectionHubState.resetSubPages()
        }
    }

    HubState {
        id: sectionHubState

        viewMode: HubState.ViewMode.Chapter
        currentChapterSlug: root.chapterSlug
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(10 * Theming.spacingMultiplier)

        // Drawer header: chapter/subpage title, back button on subpages, full-settings shortcut
        EditDrawerHeader {
            id: drawerHeader

            title: root._headerTitle
            subtitle: root._headerSubtitle
            onSubpage: root._onSubpage
            onOpenFullSettings: root.openFullSettings(root.chapterSlug)
            onBack: sectionHubState.closeSubPage()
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

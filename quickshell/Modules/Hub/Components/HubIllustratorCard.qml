pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Rows
import qs.Components.Shapes
import qs.Modules.Hub
import qs.Modules.Hub.Components

// Connected card shell with optional HubIllustratorHeader and active-page gating.
MatusConnectedRect {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool alwaysShowSubtitle: false
    property int shape: MaterialShape.Shape.Cookie9Sided
    property string rightText: ""
    property alias trailing: header.trailing
    property bool showHeader: root.title !== "" || root.icon !== ""
    property bool pageShown: true
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? HubRegistry.cardTone("style")
    readonly property bool pageActive: root.pageShown && root.visible && (QsWindow.window ? (QsWindow.window.isOpen ?? QsWindow.window.visible ?? false) : true)
    property real contentPadding: Math.round(14 * Theming.paddingMultiplier)
    property real contentSpacing: Math.round(10 * Theming.spacingMultiplier)
    default property alias content: contentCol.data

    implicitHeight: mainCol.implicitHeight + root.contentPadding * 2

    ColumnLayout {
        id: mainCol

        anchors.fill: parent
        anchors.margins: root.contentPadding
        spacing: root.contentSpacing

        HubIllustratorHeader {
            id: header

            visible: root.showHeader
            icon: root.icon
            title: root.title
            subtitle: root.subtitle
            alwaysShowSubtitle: root.alwaysShowSubtitle
            shape: root.shape
            rightText: root.rightText
            tone: root.effTone
        }

        ColumnLayout {
            id: contentCol

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.contentSpacing
        }
    }
}

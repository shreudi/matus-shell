pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Shared header row for edit-mode drawer sections.
RowLayout {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool onSubpage: false

    signal openFullSettings
    signal back

    function replayPops(): void {
        headerTitlePop.reset()
        headerSubtitlePop.reset()
        Qt.callLater(headerTitlePop.start)
        Qt.callLater(headerSubtitlePop.start)
    }

    Layout.fillWidth: true
    Layout.leftMargin: Theming.spacingSm
    Layout.rightMargin: Theming.spacingSm
    spacing: Math.round(10 * Theming.spacingMultiplier)

    Component.onCompleted: root.replayPops()
    onOnSubpageChanged: root.replayPops()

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
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Math.round(1 * Theming.spacingMultiplier)

        MatusText {
            id: headerTitle

            Layout.fillWidth: true
            text: root.title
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
            text: root.subtitle
            elide: Text.ElideRight
            size: Theming.fontSizeSmaller
            color: Theming.surfaceVariantOn
            opacity: 0.0
            scale: 0.9
        }
    }

    // Open full Hub settings for this section
    MatusIconButton {
        visible: !root.onSubpage
        Layout.alignment: Qt.AlignVCenter
        iconName: "open_in_new"
        buttonSize: Theming.iconCircleSize
        iconSize: Theming.iconSizeSm
        bgColor: Theming.primaryContainer
        iconColor: Theming.primaryContainerOn
        restShape: MaterialShape.Shape.Cookie9Sided
        morphShape: MaterialShape.Shape.Cookie9Sided
        onClicked: root.openFullSettings()
    }

    // Return from subpage to section home
    MatusIconButton {
        visible: root.onSubpage
        Layout.alignment: Qt.AlignVCenter
        iconName: "arrow_back"
        buttonSize: Theming.iconCircleSize
        iconSize: Theming.iconSizeSm
        bgColor: Theming.primaryContainer
        iconColor: Theming.primaryContainerOn
        restShape: MaterialShape.Shape.Cookie9Sided
        morphShape: MaterialShape.Shape.Cookie9Sided
        onClicked: root.back()
    }
}

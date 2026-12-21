pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Visual

// Placeholder view for edit-mode sections not implemented yet
Item {
    id: root

    property string section: "bar"

    readonly property var _sectionTitles: ({
            "bar": "Bar editor",
            "dock": "Dock editor",
            "wallpaper": "Wallpaper editor",
            "style": "Style editor"
        })

    signal openFullSettings

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width
        spacing: Theming.spacingMd

        MatusIcon {
            Layout.alignment: Qt.AlignHCenter
            text: "construction"
            color: Theming.primary
            font.pixelSize: Theming.iconSizeXXl * 2
        }

        MatusText {
            Layout.alignment: Qt.AlignHCenter
            text: root._sectionTitles[root.section] ?? "Editor"
            color: Theming.surfaceOn
            size: Theming.fontSizeHuge
            weight: MatusText.Weight.DemiBold
        }

        MatusText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "This edit section is currently under development."
            color: Theming.surfaceVariantOn
            size: Theming.fontSizeSmall
        }

        // Open the corresponding Hub chapter and exit edit mode
        MatusButton {
            Layout.alignment: Qt.AlignHCenter
            size: MatusButton.Size.M
            iconName: "open_in_new"
            text: "Open full settings"
            customColor: Theming.primaryContainer
            customTextColor: Theming.primaryContainerOn
            onClicked: root.openFullSettings()
        }
    }
}

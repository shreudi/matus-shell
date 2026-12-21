pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Components.Buttons
import qs.Components.Visual

// Edit-mode header style picker chip row.
Item {
    id: root

    property string currentStyle: "banner"
    readonly property string _normalizedStyle: HeaderStyles.normalize(root.currentStyle)

    signal styleSelected(string style)

    implicitWidth: pickerCol.implicitWidth
    implicitHeight: pickerCol.implicitHeight

    ColumnLayout {
        id: pickerCol

        anchors.fill: parent
        spacing: Theming.spacingSm

        MatusText {
            text: "Header style"
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.DemiBold
            color: Theming.surfaceVariantOn
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theming.spacingSm

            Repeater {
                model: HeaderStyles.styles

                delegate: MatusChip {
                    required property var modelData

                    Layout.fillWidth: true
                    text: modelData.label
                    size: MatusChip.Size.M
                    active: root._normalizedStyle === modelData.id
                    onClicked: root.styleSelected(modelData.id)
                }
            }
        }
    }
}

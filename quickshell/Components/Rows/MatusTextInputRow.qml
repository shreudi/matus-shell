import QtQuick
import qs.Core
import qs.Components.Buttons
import qs.Components.Inputs

// Settings row with a title and reset action above a full-width text field.
MatusConnectedRect {
    id: root

    property alias title: rowLayout.title
    property alias subtitle: rowLayout.subtitle
    property alias iconName: rowLayout.iconName
    property alias iconActiveName: rowLayout.iconActiveName
    property alias active: rowLayout.active
    property alias showIconCircle: rowLayout.showIconCircle
    property string inputText: ""
    // Opt-in: when set, submitted text and reset go to this config path itself.
    property string configKey: ""
    property var defaultValue: undefined
    property string placeholderText: ""
    property bool inputEnabled: true
    property var inputValidator: null
    property bool commitOnFocusLoss: false
    // Auto-computed when a defaultValue is provided; pages may still bind it explicitly.
    property bool isModified: root.defaultValue !== undefined && root.inputText !== root.defaultValue
    property bool showReset: true
    property bool showUnfocusedBorder: true
    property alias textInput: inputField
    property alias rightChildren: rowLayout.rightChildren
    readonly property real _horizontalInset: Math.round(16 * Theming.paddingMultiplier)
    readonly property real _verticalInset: Math.round(12 * Theming.paddingMultiplier)

    signal textSubmitted(string text)
    signal resetClicked

    function _commitText(t: string) {
        if (root.configKey)
            MatusConfig.commitPathValue(root.configKey, t)
        root.textSubmitted(t)
    }

    enabled: root.inputEnabled
    // Live width hint for ColumnLayout parents (no fallback-hint capture).
    implicitWidth: parent ? parent.width : 0
    height: contentColumn.implicitHeight + (root._verticalInset * 2)
    implicitHeight: height

    Column {
        id: contentColumn

        x: root._horizontalInset
        y: root._verticalInset
        width: parent.width - (root._horizontalInset * 2)
        spacing: Theming.spacingLg

        // Header with the title and top-right reset action.
        Item {
            id: headerItem

            width: parent.width
            height: Math.max(Theming.iconCircleSize, rowLayout.implicitHeight)
            implicitHeight: height

            MatusRowLayout {
                id: rowLayout

                anchors.fill: parent
                anchors.leftMargin: 0
                anchors.rightMargin: 0
                tone: root.effTone
                rightChildren: [
                    MatusResetButton {
                        tone: root.effTone
                        isModified: root.isModified && root.showReset
                        onClicked: {
                            if (root.configKey && root.defaultValue !== undefined)
                                MatusConfig.commitPathValue(root.configKey, root.defaultValue, true)
                            root.resetClicked()
                            inputField.text = Qt.binding(function () {
                                return root.inputText
                            })
                        }
                    }
                ]
            }
        }

        // Inset, full-width text field.
        Item {
            id: inputContainer

            width: parent.width
            height: Theming.rowHeightTall

            Rectangle {
                anchors.fill: parent
                radius: Theming.radiusMd
                color: Theming.withAlpha(Theming.surface, MatusConfig.appearance.layerTransparency)
            }

            StyledTextInput {
                id: inputField

                anchors.fill: parent
                tone: root.effTone
                radius: Theming.radiusMd
                showUnfocusedBorder: root.showUnfocusedBorder
                horizontalAlignment: Text.AlignLeft
                fontAxes: Theming.fontAxesRegular
                validator: root.inputValidator
                inputEnabled: root.inputEnabled
                placeholderText: root.placeholderText
                text: root.inputText
                onAccepted: {
                    if (!root.inputValidator || acceptableInput)
                        root._commitText(text.trim())

                    textInput.focus = false
                }
                onFocusLost: {
                    if (root.commitOnFocusLoss) {
                        if (text.trim() !== root.inputText)
                            root._commitText(text.trim())
                    } else if (root.inputValidator && !acceptableInput) {
                        text = Qt.binding(function () {
                            return root.inputText
                        })
                    }
                }
            }
        }
    }
}

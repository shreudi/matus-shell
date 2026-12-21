pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Visual

// Credential form shared between PolkitDialog and DynamicIsland.
Item {
    id: root

    property bool isOpen: false

    readonly property var _flow: MatusPolkitService.activeFlow
    readonly property string _flowUser: (root._flow && root._flow.selectedIdentity) ? (root._flow.selectedIdentity.displayName || root._flow.selectedIdentity.string) : ""
    property string _errorText: ""
    property bool _inputPasswordVisible: root._flow ? root._flow.responseVisible : false
    property bool _failurePending: false

    signal cancelled

    function forceFocusInput(): void {
        Qt.callLater(function () {
            inputField.forceActiveFocus()
        })
    }

    function _resetFields(): void {
        inputField.text = ""
        root._errorText = ""
        root._failurePending = false
        failureTimer.stop()
        errorClearTimer.stop()
    }

    function _cancel(): void {
        const f = MatusPolkitService.activeFlow
        if (f)
            f.cancelAuthenticationRequest()
        root.cancelled()
    }

    function _submit(): void {
        const f = MatusPolkitService.activeFlow
        if (inputField.text.length > 0 && f && f.isResponseRequired)
            f.submit(inputField.text)
    }

    implicitWidth: Math.round(400 * Theming.paddingMultiplier)
    implicitHeight: authColumn.implicitHeight

    onIsOpenChanged: {
        if (root.isOpen) {
            root._resetFields()
            root.forceFocusInput()
        }
    }

    Keys.onEscapePressed: event => {
        root._cancel()
        event.accepted = true
    }

    ColumnLayout {
        id: authColumn

        anchors.fill: parent
        spacing: Theming.spacingMd

        // Prompt header
        MatusText {
            Layout.fillWidth: true
            text: root._flowUser ? "Authentication Required (" + root._flowUser + ")" : "Authentication Required"
            size: Theming.fontSizeLarge
            weight: MatusText.Weight.DemiBold
            wrapMode: Text.WordWrap
        }

        // Polkit flow message
        MatusText {
            Layout.fillWidth: true
            visible: root._flow && root._flow.message !== ""
            text: root._flow ? root._flow.message : ""
            textFormat: Text.PlainText
            color: Theming.surfaceVariantOn
            size: Theming.fontSizeSmallie
            wrapMode: Text.WordWrap
        }

        // Password input
        StyledTextInput {
            id: inputField

            Layout.fillWidth: true
            Layout.topMargin: Theming.spacingSm
            placeholderText: (root._flow && root._flow.inputPrompt) ? root._flow.inputPrompt : "Password"
            passwordToggle: root._flow ? !root._flow.responseVisible : true
            passwordVisible: root._inputPasswordVisible
            onPasswordVisibleChanged: root._inputPasswordVisible = passwordVisible
            onAccepted: root._submit()
        }

        // Error message row
        RowLayout {
            Layout.fillWidth: true
            visible: root._errorText !== ""
            spacing: Theming.spacingSm

            MatusIcon {
                Layout.alignment: Qt.AlignTop
                text: "error"
                color: Theming.error
                font.pixelSize: Theming.fontSizeSmallie
            }

            MatusText {
                Layout.fillWidth: true
                text: root._errorText
                color: Theming.error
                size: Theming.fontSizeSmallie
                wrapMode: Text.WordWrap
            }
        }

        // Action buttons
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theming.spacingSm
            spacing: Theming.spacingSm

            MatusButton {
                Layout.fillWidth: true
                text: "Cancel"
                size: MatusButton.Size.S
                textAlignment: Text.AlignHCenter
                onClicked: root._cancel()
            }

            MatusButton {
                Layout.fillWidth: true
                text: "Authenticate"
                enabled: inputField.text.length > 0 && MatusPolkitService.activeFlow && MatusPolkitService.activeFlow.isResponseRequired
                customColor: Theming.primary
                customTextColor: Theming.primaryOn
                size: MatusButton.Size.S
                textAlignment: Text.AlignHCenter
                onClicked: root._submit()
            }
        }
    }

    Connections {
        function onAuthenticationFailed() {
            root._errorText = "Authentication failed, please try again."
            inputField.text = ""
            root.forceFocusInput()
            root._failurePending = true
            failureTimer.restart()
        }

        function onSupplementaryMessageChanged() {
            if (root._failurePending)
                return
            const f = MatusPolkitService.activeFlow
            if (f && f.supplementaryMessage) {
                errorClearTimer.stop()
                root._errorText = f.supplementaryMessage
            } else {
                errorClearTimer.restart()
            }
        }

        function onInputPromptChanged() {
            const f = MatusPolkitService.activeFlow
            if (f && f.inputPrompt)
                inputField.text = ""
        }

        function onIsResponseRequiredChanged() {
            const f = MatusPolkitService.activeFlow
            if (f && f.isResponseRequired)
                root.forceFocusInput()
        }

        target: MatusPolkitService.activeFlow
    }

    Timer {
        id: errorClearTimer

        interval: 3000
        onTriggered: root._errorText = ""
    }

    Timer {
        id: failureTimer

        interval: 3000
        onTriggered: {
            root._failurePending = false
            const f = MatusPolkitService.activeFlow
            root._errorText = (f && f.supplementaryMessage) ? f.supplementaryMessage : ""
        }
    }
}

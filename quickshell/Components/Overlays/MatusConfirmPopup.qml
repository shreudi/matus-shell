import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Overlays
import qs.Components.Visual

Item {
    id: root

    enum Mode {
        Default,
        Password,
        Credentials
    }

    property var bar: null
    readonly property bool isOpen: popupLoader.item ? popupLoader.item.isOpen : false
    property string title: ""
    property string subtitle: ""
    property string description: ""
    property string confirmLabel: "Confirm"
    property string cancelLabel: "Cancel"
    property bool showCancel: true
    property bool showConfirm: true
    property color confirmColor: Theming.primary
    property color confirmTextColor: Theming.primaryOn
    property bool confirmEnabled: true
    property int mode: MatusConfirmPopup.Mode.Default
    property int modalWidth: 400
    property bool closeOnConfirm: true
    property string errorText: ""

    property bool showInput: mode === MatusConfirmPopup.Mode.Password || mode === MatusConfirmPopup.Mode.Credentials
    property string inputLabel: ""
    property string inputText: ""
    property bool inputPasswordToggle: mode === MatusConfirmPopup.Mode.Password || mode === MatusConfirmPopup.Mode.Credentials
    property bool inputPasswordVisible: false

    property bool showIdentityInput: mode === MatusConfirmPopup.Mode.Credentials
    property string identityLabel: ""
    property string identityText: ""

    signal confirmed
    signal cancelled

    function show(t, sub, desc, btnLabel) {
        if (!bar)
            return
        if (t !== undefined)
            title = t || ""

        if (sub !== undefined)
            subtitle = sub || ""

        if (desc !== undefined)
            description = desc || ""

        if (btnLabel !== undefined && btnLabel !== null && btnLabel !== "")
            confirmLabel = btnLabel

        if (showInput) {
            inputText = ""
            inputPasswordVisible = false
        }
        if (showIdentityInput)
            identityText = ""

        // LazyLoader creates synchronously on activation
        if (!popupLoader.active)
            popupLoader.active = true

        if (popupLoader.item)
            popupLoader.item.openPopup()
    }

    function close() {
        if (popupLoader.item)
            popupLoader.item.closePopup()
    }

    // Destroy modal after close animation so rare-action popups don't stay resident
    Connections {
        function onCloseFinished() {
            popupLoader.active = false
        }

        target: popupLoader.item
    }

    LazyLoader {
        id: popupLoader

        active: false

        Item {
            id: body

            readonly property bool isOpen: overlay.isOpen

            signal closeFinished

            function openPopup() {
                overlay.open()
                if (root.showInput || root.showIdentityInput)
                    Qt.callLater(body.focusInput)
            }

            function closePopup() {
                overlay.close()
            }

            function focusInput() {
                // Focus identity first when present; password otherwise.
                if (root.showIdentityInput)
                    identityField.forceActiveFocus()
                else if (root.showInput)
                    inputField.forceActiveFocus()
            }

            MatusCenteredModal {
                id: overlay

                bar: root.bar
                windowNamespace: "matushell:cc:popup"
                modalWidth: Math.min((root.bar && root.bar.screen) ? root.bar.screen.width - 80 : root.modalWidth, root.modalWidth)
                modalHeight: modalContent.implicitHeight + Theming.spacingXl * 2
                onCloseRequested: {
                    root.cancelled()
                    overlay.close()
                }
                onCloseFinished: body.closeFinished()

                ColumnLayout {
                    id: modalContent

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theming.spacingXl
                    spacing: Theming.spacingMd

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theming.spacingSm

                        MatusText {
                            Layout.fillWidth: true
                            text: root.title
                            size: Theming.fontSizeHuge
                            weight: MatusText.Weight.DemiBold
                            wrapMode: Text.WordWrap
                        }

                        MatusText {
                            Layout.fillWidth: true
                            visible: root.subtitle !== ""
                            text: root.subtitle
                            color: Theming.surfaceVariantOn
                            size: Theming.fontSizeSmallie
                            elide: Text.ElideRight
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        visible: root.description !== ""
                        text: root.description
                        textFormat: Text.PlainText
                        color: Theming.surfaceVariantOn
                        size: Theming.fontSizeSmallie
                        wrapMode: Text.WordWrap
                    }

                    StyledTextInput {
                        id: identityField

                        visible: root.showIdentityInput
                        Layout.fillWidth: true
                        placeholderText: root.identityLabel !== "" ? root.identityLabel : "Identity"
                        text: root.identityText
                        onTextEdited: text => root.identityText = text
                        onAccepted: {
                            if (root.showInput)
                                inputField.forceActiveFocus()
                        }
                        onTabPressed: event => {
                            if (root.showInput) {
                                event.accepted = true
                                inputField.forceActiveFocus()
                            }
                        }
                        onBacktabPressed: event => {
                            if (root.showInput) {
                                event.accepted = true
                                inputField.forceActiveFocus()
                            }
                        }
                    }

                    StyledTextInput {
                        id: inputField

                        visible: root.showInput
                        Layout.fillWidth: true
                        placeholderText: root.inputLabel !== "" ? root.inputLabel : (root.mode === MatusConfirmPopup.Mode.Password ? "Password" : "")
                        passwordToggle: root.inputPasswordToggle
                        text: root.inputText
                        onTextEdited: text => root.inputText = text
                        onPasswordVisibleChanged: root.inputPasswordVisible = passwordVisible
                        onAccepted: {
                            if (root.confirmEnabled) {
                                root.confirmed()
                                if (root.closeOnConfirm)
                                    root.close()
                            }
                        }
                        onTabPressed: event => {
                            if (root.showIdentityInput) {
                                event.accepted = true
                                identityField.forceActiveFocus()
                            }
                        }
                        onBacktabPressed: event => {
                            if (root.showIdentityInput) {
                                event.accepted = true
                                identityField.forceActiveFocus()
                            }
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        visible: root.errorText !== ""
                        text: root.errorText
                        color: Theming.error
                        size: Theming.fontSizeSmallie
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        spacing: Theming.spacingSm

                        MatusButton {
                            id: cancelButton

                            visible: root.showCancel
                            text: root.cancelLabel
                            size: MatusButton.Size.S
                            textAlignment: Text.AlignHCenter
                            onClicked: {
                                root.cancelled()
                                root.close()
                            }
                        }

                        MatusButton {
                            id: confirmButton

                            visible: root.showConfirm
                            text: root.confirmLabel
                            enabled: root.confirmEnabled
                            customColor: root.confirmColor
                            customTextColor: root.confirmTextColor
                            size: MatusButton.Size.S
                            textAlignment: Text.AlignHCenter
                            onClicked: {
                                root.confirmed()
                                if (root.closeOnConfirm)
                                    root.close()
                            }
                        }
                    }
                }
            }

            // Keep body fields in sync when root state resets while the popup is open.
            Connections {
                function onInputTextChanged() {
                    if (inputField.text !== root.inputText)
                        inputField.text = root.inputText
                }

                function onIdentityTextChanged() {
                    if (identityField.text !== root.identityText)
                        identityField.text = root.identityText
                }

                function onInputPasswordVisibleChanged() {
                    if (inputField.passwordVisible !== root.inputPasswordVisible)
                        inputField.passwordVisible = root.inputPasswordVisible
                }

                target: root
            }
        }
    }
}

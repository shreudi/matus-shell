import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// Material stepper
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property string suffix: ""
    property bool enabled: true
    property bool editable: true
    property bool wheelEnabled: true
    property real baseHeight: Theming.rowHeightSlim
    property real radius: height / 2
    property real outerRadius: root.radius
    property real innerRadius: Theming.radiusTrack
    property real pressedRadius: Theming.radiusSm
    property real buttonSpacing: Math.round(2 * Theming.spacingMultiplier)
    property var tone: null
    property bool soundEnabled: true

    property bool _isEditing: false
    readonly property var effTone: root.tone ?? QsWindow.window?.currentTone ?? null
    readonly property color _activeColor: root.effTone ? root.effTone.acc : Theming.primary
    readonly property color _activeColorOn: root.effTone ? root.effTone.accOn : Theming.primaryOn
    readonly property color _inactiveColor: root.effTone ? root.effTone.bg : Theming.secondaryContainer
    readonly property color _inactiveColorOn: root.effTone ? root.effTone.on : Theming.secondaryContainerOn

    readonly property bool _canDecrement: root.enabled && root.value > root.from
    readonly property bool _canIncrement: root.enabled && root.value < root.to
    readonly property string _formattedText: {
        var rounded = Math.round(root.value * 100000) / 100000
        var s = root.suffix.trim()
        return s !== "" ? (rounded + " " + s) : ("" + rounded)
    }

    signal valueModified(real newValue)

    function increment() {
        if (root._isEditing)
            root.commitEditing()
        var next = Math.min(root.to, Math.round((root.value + root.stepSize) * 100000) / 100000)
        if (next > root.value) {
            root.value = next
            if (root.soundEnabled)
                MatusSoundService.playUi("ui-tick")
            root.valueModified(root.value)
        } else {
            root.stopAutoRepeat()
        }
    }

    function decrement() {
        if (root._isEditing)
            root.commitEditing()
        var next = Math.max(root.from, Math.round((root.value - root.stepSize) * 100000) / 100000)
        if (next < root.value) {
            root.value = next
            if (root.soundEnabled)
                MatusSoundService.playUi("ui-tick")
            root.valueModified(root.value)
        } else {
            root.stopAutoRepeat()
        }
    }

    function startEditing() {
        if (!root.editable || !root.enabled)
            return
        root._isEditing = true
        textInput.text = "" + (Math.round(root.value * 100000) / 100000)
        textInput.forceActiveFocus()
        textInput.selectAll()
    }

    function commitEditing() {
        if (!root._isEditing)
            return
        var raw = textInput.text.trim()
        var parsed = parseFloat(raw)
        if (!isNaN(parsed)) {
            var clamped = Math.max(root.from, Math.min(root.to, parsed))
            var cleaned = Math.round(clamped * 100000) / 100000
            if (cleaned !== root.value) {
                root.value = cleaned
                root.valueModified(root.value)
            }
        }
        root._isEditing = false
        textInput.focus = false
    }

    function cancelEditing() {
        root._isEditing = false
        textInput.focus = false
    }

    function startAutoRepeat(action, canContinue) {
        // Arm before action(): stepping onto from/to disables the MouseArea and
        // fires onCanceled -> stopAutoRepeat() synchronously inside action().
        autoRepeatStepTimer.stepAction = action
        autoRepeatInitialTimer.restart()
        action()
        if (canContinue && !canContinue())
            root.stopAutoRepeat()
    }

    function stopAutoRepeat() {
        autoRepeatInitialTimer.stop()
        autoRepeatStepTimer.stop()
        autoRepeatStepTimer.stepAction = null
    }

    implicitHeight: root.baseHeight
    // Grow past the default width when the formatted value + suffix needs more room
    implicitWidth: Math.max(Math.round(140 * Theming.paddingMultiplier), root.baseHeight * 2 + centerBox.implicitWidth + root.buttonSpacing * 2)

    Component.onDestruction: root.stopAutoRepeat()

    Timer {
        id: autoRepeatInitialTimer

        interval: 400
        onTriggered: autoRepeatStepTimer.start()
    }

    Timer {
        id: autoRepeatStepTimer

        property var stepAction: null

        interval: 60
        repeat: true
        onTriggered: {
            if (stepAction)
                stepAction()
        }
    }

    WheelHandler {
        id: wheelHandler

        enabled: root.enabled && root.wheelEnabled
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function (event) {
            if (event.angleDelta.y > 0)
                root.increment()
            else if (event.angleDelta.y < 0)
                root.decrement()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: root.buttonSpacing

        // Decrement button
        Rectangle {
            id: decBtn

            Layout.preferredWidth: root.height
            Layout.fillHeight: true
            topLeftRadius: (decMouse.containsPress && root._canDecrement) ? root.pressedRadius : root.outerRadius
            bottomLeftRadius: (decMouse.containsPress && root._canDecrement) ? root.pressedRadius : root.outerRadius
            topRightRadius: (decMouse.containsPress && root._canDecrement) ? root.pressedRadius : root.innerRadius
            bottomRightRadius: (decMouse.containsPress && root._canDecrement) ? root.pressedRadius : root.innerRadius
            scale: decMouse.containsPress && root._canDecrement ? 0.96 : (decMouse.containsMouse && root._canDecrement ? 1.01 : 1.0)
            color: {
                if (root.enabled && !root._canDecrement)
                    return Theming.withAlpha(root._inactiveColor, Theming.opacityDisabled)
                if (decMouse.containsPress && root._canDecrement)
                    return root._activeColor
                if (decMouse.containsMouse && root._canDecrement)
                    return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityHover)
                return root._inactiveColor
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on topLeftRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on bottomLeftRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on topRightRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on bottomRightRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            MatusRipple {
                id: decRipple

                anchors.fill: parent
                topLeftRadius: decBtn.topLeftRadius
                topRightRadius: decBtn.topRightRadius
                bottomLeftRadius: decBtn.bottomLeftRadius
                bottomRightRadius: decBtn.bottomRightRadius
                rippleColor: root._activeColorOn
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "remove"
                font.pixelSize: Theming.iconSizeSm
                color: {
                    if (root.enabled && !root._canDecrement)
                        return Theming.withAlpha(root._inactiveColorOn, Theming.opacityDisabled)
                    if (decMouse.containsPress && root._canDecrement)
                        return root._activeColorOn
                    return root._inactiveColorOn
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MouseArea {
                id: decMouse

                anchors.fill: parent
                enabled: root._canDecrement
                hoverEnabled: true
                cursorShape: root._canDecrement ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: function (mouse) {
                    if (root._canDecrement) {
                        decRipple.triggerRipple(mouse.x, mouse.y)
                        root.startAutoRepeat(root.decrement, () => root._canDecrement)
                    }
                }
                onReleased: root.stopAutoRepeat()
                onCanceled: root.stopAutoRepeat()
            }
        }

        // Center value container
        Rectangle {
            id: centerBox

            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: Math.max(displayLabel.implicitWidth + Math.round(16 * Theming.paddingMultiplier), root.height)
            radius: root.innerRadius
            color: {
                if (textInput.activeFocus)
                    return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityHover)
                if (centerMouse.containsMouse && root.editable && root.enabled)
                    return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityHover)
                return root._inactiveColor
            }
            border.width: textInput.activeFocus ? Math.max(1, Math.round(1 * Theming.paddingMultiplier)) : 0
            border.color: root._activeColor

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on border.width {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusText {
                id: displayLabel

                visible: !root._isEditing
                anchors.fill: parent
                anchors.leftMargin: Math.round(4 * Theming.spacingMultiplier)
                anchors.rightMargin: Math.round(4 * Theming.spacingMultiplier)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root._formattedText
                color: root._inactiveColorOn
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                elide: Text.ElideRight
            }

            TextInput {
                id: textInput

                // matus-text-keep: editable QML TextInput primitive for inline numeric input
                visible: root._isEditing
                anchors.fill: parent
                anchors.leftMargin: Math.round(4 * Theming.spacingMultiplier)
                anchors.rightMargin: Math.round(4 * Theming.spacingMultiplier)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.family: Theming.fontFamily
                font.pixelSize: Theming.fontSizeNormal
                font.variableAxes: Theming.fontAxes(Theming.fontSizeNormal, Theming.fontAxisWeight("demibold"), Theming.fontRoundForSize(Theming.fontSizeNormal))
                color: root._inactiveColorOn
                selectionColor: Theming.withAlpha(root._activeColor, 0.4)
                selectedTextColor: root._inactiveColorOn
                selectByMouse: true
                cursorDelegate: Rectangle {
                    visible: textInput.cursorVisible
                    color: root._activeColor
                    radius: Theming.radiusTrack
                    width: Math.max(1, Math.round(2 * Theming.paddingMultiplier))
                }
                onAccepted: root.commitEditing()
                onActiveFocusChanged: {
                    if (!activeFocus && root._isEditing)
                        root.commitEditing()
                }
                Keys.onEscapePressed: root.cancelEditing()
                Keys.onTabPressed: root.commitEditing()
                Keys.onBacktabPressed: root.commitEditing()
            }

            MouseArea {
                id: centerMouse

                anchors.fill: parent
                enabled: root.enabled && root.editable
                hoverEnabled: true
                cursorShape: (root.editable && root.enabled && !root._isEditing) ? Qt.PointingHandCursor : (root._isEditing ? Qt.IBeamCursor : Qt.ArrowCursor)
                onClicked: {
                    if (!root._isEditing)
                        root.startEditing()
                }
            }
        }

        // Increment button
        Rectangle {
            id: incBtn

            Layout.preferredWidth: root.height
            Layout.fillHeight: true
            topRightRadius: (incMouse.containsPress && root._canIncrement) ? root.pressedRadius : root.outerRadius
            bottomRightRadius: (incMouse.containsPress && root._canIncrement) ? root.pressedRadius : root.outerRadius
            topLeftRadius: (incMouse.containsPress && root._canIncrement) ? root.pressedRadius : root.innerRadius
            bottomLeftRadius: (incMouse.containsPress && root._canIncrement) ? root.pressedRadius : root.innerRadius
            scale: incMouse.containsPress && root._canIncrement ? 0.96 : (incMouse.containsMouse && root._canIncrement ? 1.01 : 1.0)
            color: {
                if (root.enabled && !root._canIncrement)
                    return Theming.withAlpha(root._inactiveColor, Theming.opacityDisabled)
                if (incMouse.containsPress && root._canIncrement)
                    return root._activeColor
                if (incMouse.containsMouse && root._canIncrement)
                    return Theming.mix(root._inactiveColorOn, root._inactiveColor, Theming.opacityHover)
                return root._inactiveColor
            }

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on color {
                MatusColorAnim {
                    type: MatusAnim.FastEffects
                }
            }

            Behavior on topLeftRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on bottomLeftRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on topRightRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            Behavior on bottomRightRadius {
                MatusAnim {
                    type: MatusAnim.EmphasizedSmall
                }
            }

            MatusRipple {
                id: incRipple

                anchors.fill: parent
                topLeftRadius: incBtn.topLeftRadius
                topRightRadius: incBtn.topRightRadius
                bottomLeftRadius: incBtn.bottomLeftRadius
                bottomRightRadius: incBtn.bottomRightRadius
                rippleColor: root._activeColorOn
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "add"
                font.pixelSize: Theming.iconSizeSm
                color: {
                    if (root.enabled && !root._canIncrement)
                        return Theming.withAlpha(root._inactiveColorOn, Theming.opacityDisabled)
                    if (incMouse.containsPress && root._canIncrement)
                        return root._activeColorOn
                    return root._inactiveColorOn
                }

                Behavior on color {
                    MatusColorAnim {
                        type: MatusAnim.FastEffects
                    }
                }
            }

            MouseArea {
                id: incMouse

                anchors.fill: parent
                enabled: root._canIncrement
                hoverEnabled: true
                cursorShape: root._canIncrement ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: function (mouse) {
                    if (root._canIncrement) {
                        incRipple.triggerRipple(mouse.x, mouse.y)
                        root.startAutoRepeat(root.increment, () => root._canIncrement)
                    }
                }
                onReleased: root.stopAutoRepeat()
                onCanceled: root.stopAutoRepeat()
            }
        }
    }
}

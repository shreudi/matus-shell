pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

Item {
    id: root

    property bool isError: MatusLockService.isError
    property bool isAuthenticating: MatusLockService.isAuthenticating
    property bool isUnlocking: MatusLockService.unlocking
    property bool isCapsLock: MatusLockService.capsLock
    property string errorMessage: "Incorrect password"

    function show(msg): void {
        if (msg)
            root.errorMessage = msg
        shakeAnim.restart()
    }

    function dismiss(): void {
        MatusLockService.isError = false
    }

    implicitHeight: Math.round(40 * Theming.paddingMultiplier)
    implicitWidth: {
        if (root.isError)
            return errorRow.implicitWidth + Math.round(28 * Theming.paddingMultiplier)
        if (root.isAuthenticating)
            return authRow.implicitWidth + Math.round(28 * Theming.paddingMultiplier)
        if (root.isUnlocking)
            return unlockRow.implicitWidth + Math.round(28 * Theming.paddingMultiplier)
        if (root.isCapsLock)
            return capsRow.implicitWidth + Math.round(28 * Theming.paddingMultiplier)
        return normalRow.implicitWidth + Math.round(24 * Theming.paddingMultiplier)
    }
    width: implicitWidth
    height: implicitHeight
    transform: Translate {
        id: shakeTransform
    }

    onIsErrorChanged: {
        if (root.isError)
            root.show()
    }

    Behavior on implicitWidth {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Shadowed glass pill background (MultiEffect avoids dark fill behind translucent glass)
    Rectangle {
        id: bgRect

        readonly property real _baseAlpha: (MatusConfig.configLoaded ? MatusConfig.lockscreen.elementTransparency : 88) / 100

        anchors.fill: parent
        radius: height / 2
        color: {
            if (root.isError)
                return Theming.withAlpha(Theming.errorContainer, 0.92)
            if (root.isUnlocking)
                return Theming.withAlpha(Theming.primaryContainer, 0.92)
            return Theming.withAlpha(Theming.surfaceContainerHigh, bgRect._baseAlpha)
        }

        layer.enabled: root.visible && MatusConfig.appearance.shadowsEnabled
        layer.smooth: true
        layer.effect: MultiEffect {
            shadowEnabled: MatusConfig.appearance.shadowsEnabled
            blurMax: Theming.shellShadowBlurMax
            shadowColor: Theming.shellShadowColor
            shadowOpacity: Theming.shellShadowOpacity
        }

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }
    }

    SequentialAnimation {
        id: shakeAnim

        running: false

        NumberAnimation {
            target: shakeTransform
            property: "x"
            to: -6
            duration: MatusMotion.durationShort1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: shakeTransform
            property: "x"
            to: 6
            duration: MatusMotion.durationShort1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: shakeTransform
            property: "x"
            to: -4
            duration: MatusMotion.durationShort1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: shakeTransform
            property: "x"
            to: 4
            duration: MatusMotion.durationShort1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }

        NumberAnimation {
            target: shakeTransform
            property: "x"
            to: 0
            duration: MatusMotion.durationShort1
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveFastSpatial
        }
    }

    // Locked state
    RowLayout {
        id: normalRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        opacity: (!root.isError && !root.isAuthenticating && !root.isUnlocking && !root.isCapsLock) ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Math.round(18 * Theming.fontMultiplier)
            text: "lock"
            fill: 1
            color: Theming.surfaceOn
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            text: "Locked"
            color: Theming.surfaceOn
        }
    }

    // Caps Lock state
    RowLayout {
        id: capsRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        opacity: (root.isCapsLock && !root.isError && !root.isAuthenticating && !root.isUnlocking) ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Math.round(18 * Theming.fontMultiplier)
            text: "keyboard_capslock"
            fill: 1
            color: Theming.surfaceOn
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            text: "Caps Lock ON"
            color: Theming.surfaceOn
        }
    }

    // Authenticating state
    RowLayout {
        id: authRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        opacity: (root.isAuthenticating && !root.isError) ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusSpinner {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Math.round(16 * Theming.fontMultiplier)
            color: Theming.primary
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            text: "Authenticating..."
            color: Theming.surfaceOn
        }
    }

    // Unlocking state
    RowLayout {
        id: unlockRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        opacity: (root.isUnlocking && !root.isError) ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Math.round(18 * Theming.fontMultiplier)
            text: "lock_open"
            fill: 1
            color: Theming.primaryContainerOn
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            text: "Unlocked"
            color: Theming.primaryContainerOn
        }
    }

    // Error state
    RowLayout {
        id: errorRow

        anchors.centerIn: parent
        spacing: Theming.spacingSm
        opacity: root.isError ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            MatusAnim {
                type: MatusAnim.FastEffects
            }
        }

        MatusIcon {
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Math.round(18 * Theming.fontMultiplier)
            text: "error"
            fill: 1
            color: Theming.errorContainerOn
        }

        MatusText {
            Layout.alignment: Qt.AlignVCenter
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            text: root.errorMessage
            color: Theming.errorContainerOn
        }
    }
}

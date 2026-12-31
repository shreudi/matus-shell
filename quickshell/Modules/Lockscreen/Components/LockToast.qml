pragma ComponentBehavior: Bound

import "../../UnifiedShell/BlobFieldShapes.js" as BlobFieldShapes
import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.UnifiedShell

Item {
    id: root

    property bool isError: MatusLockService.isError
    property bool isAuthenticating: MatusLockService.isAuthenticating
    property bool isUnlocking: MatusLockService.unlocking
    property bool isCapsLock: MatusLockService.capsLock
    property string errorMessage: "Incorrect password"
    property Item backdropOverride: null
    property real sceneX: root.x
    property real sceneY: root.y
    property size sceneSize: Qt.size(0, 0)

    readonly property real _baseAlpha: Theming.shellSurfaceOpacity
    property color _pillColor: {
        if (root.isError)
            return Theming.errorContainer
        if (root.isUnlocking)
            return Theming.primaryContainer
        return Theming.surface
    }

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

    Behavior on _pillColor {
        MatusColorAnim {
            type: MatusAnim.FastEffects
        }
    }

    // Dedicated BlobField matching shell surface, border, shadow, and Liquid Glass chrome
    BlobField {
        id: toastField

        readonly property real _fieldPad: Math.ceil(16 + (MatusConfig.appearance.shadowsEnabled ? Theming.shellShadowBlurMax : 0))

        x: -toastField._fieldPad
        y: -toastField._fieldPad
        width: root.width + toastField._fieldPad * 2
        height: root.height + toastField._fieldPad * 2
        z: -1
        tint: root._pillColor
        floatTint: root._pillColor
        floatAlpha: (root.isError || root.isUnlocking) ? 0.92 : root._baseAlpha
        smoothing: 14
        framed: false
        shadowEnabled: MatusConfig.appearance.shadowsEnabled
        shadowRadius: Theming.shellShadowBlurMax
        shadowColor: Theming.shellShadowColor
        shadowOpacity: Theming.shellShadowOpacity
        borderWidth: Theming.shellBorderWidth
        borderColor: Theming.shellBorderBaseColor
        borderOpacity: Theming.shellBorderLayerOpacity
        liquidGlass: Theming.liquidGlassActive
        providesBackdrop: true
        backdropOverride: root.backdropOverride
        sceneOrigin: Qt.point(root.sceneX + shakeTransform.x - toastField._fieldPad, root.sceneY - toastField._fieldPad)
        sceneSize: root.sceneSize
        shapes: {
            if (root.width <= 0 || root.height <= 0)
                return []
            const r = root.height / 2
            return [BlobFieldShapes.bodyShape("lockToast", Qt.rect(toastField._fieldPad, toastField._fieldPad, root.width, root.height), {
                    tl: r,
                    tr: r,
                    br: r,
                    bl: r
                }, {
                    material: 1
                })]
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

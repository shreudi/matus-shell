pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

// Control Center header with five selectable faces (banner/compact/hero/headline/split).
Rectangle {
    id: root

    property bool isOpen: false
    property bool editMode: false
    property bool settingsOpen: false
    property bool enableBanner: true
    property string headerStyle: MatusConfig.sidebar.headerStyle

    readonly property string effectiveStyle: root.enableBanner ? HeaderStyles.normalize(root.headerStyle) : "compact"

    // Unscaled ms bases passed through MatusMotion.scaledMs() by RevealAnim/ActionButton.
    readonly property int _actionRevealDelayMs: 220
    readonly property int _actionStaggerStepMs: 35
    readonly property int _revealStep1Ms: 120
    readonly property int _revealStep2Ms: 140
    readonly property int _revealStep3Ms: 170
    readonly property int _revealStep4Ms: 200
    readonly property int _revealStep5Ms: 240

    readonly property string greetingText: {
        const hour = new Date().getHours()
        if (hour < 5)
            return "Good Night,"
        if (hour < 12)
            return "Good Morning,"
        if (hour < 18)
            return "Good Afternoon,"
        if (hour < 22)
            return "Good Evening,"
        return "Good Night,"
    }

    readonly property string formattedUsername: {
        const u = MatusSystemService.username || "User"
        return u.charAt(0).toUpperCase() + u.slice(1)
    }

    signal editModeToggled
    signal dispatchAfterCloseRequested(var actionFn)
    signal closeRequested

    implicitHeight: root.effectiveStyle === "banner" ? Math.round(200 * Theming.paddingMultiplier) : root.effectiveStyle === "hero" ? Math.round(176 * Theming.paddingMultiplier) : root.effectiveStyle === "headline" ? Math.round(124 * Theming.paddingMultiplier) : root.effectiveStyle === "split" ? Math.round(156 * Theming.paddingMultiplier) : Math.round(56 * Theming.paddingMultiplier)
    radius: Theming.radius
    color: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
    clip: true

    Behavior on implicitHeight {
        MatusAnim {
            type: MatusAnim.FastSpatial
        }
    }

    // Only the active header face is instantiated
    Loader {
        id: faceLoader

        anchors.fill: parent
        sourceComponent: {
            switch (root.effectiveStyle) {
            case "compact":
                return compactFaceComp
            case "hero":
                return heroFaceComp
            case "headline":
                return headlineFaceComp
            case "split":
                return splitFaceComp
            default:
                return bannerFaceComp
            }
        }
    }

    Component {
        id: bannerFaceComp

        BannerFace {
            anchors.fill: parent
            revealed: root.isOpen
            editMode: root.editMode
            settingsOpen: root.settingsOpen
            greetingText: root.greetingText
            formattedUsername: root.formattedUsername
            uptimeString: MatusSystemService.uptimeString
            onEditModeToggled: root.editModeToggled()
            onCloseRequested: root.closeRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }
    }

    Component {
        id: compactFaceComp

        CompactFace {
            anchors.fill: parent
            revealed: root.isOpen
            editMode: root.editMode
            settingsOpen: root.settingsOpen
            greetingText: root.greetingText
            formattedUsername: root.formattedUsername
            uptimeString: MatusSystemService.uptimeString
            onEditModeToggled: root.editModeToggled()
            onCloseRequested: root.closeRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }
    }

    Component {
        id: heroFaceComp

        HeroFace {
            anchors.fill: parent
            revealed: root.isOpen
            editMode: root.editMode
            settingsOpen: root.settingsOpen
            greetingText: root.greetingText
            formattedUsername: root.formattedUsername
            uptimeString: MatusSystemService.uptimeString
            onEditModeToggled: root.editModeToggled()
            onCloseRequested: root.closeRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }
    }

    Component {
        id: headlineFaceComp

        HeadlineFace {
            anchors.fill: parent
            revealed: root.isOpen
            editMode: root.editMode
            settingsOpen: root.settingsOpen
            greetingText: root.greetingText
            formattedUsername: root.formattedUsername
            uptimeString: MatusSystemService.uptimeString
            onEditModeToggled: root.editModeToggled()
            onCloseRequested: root.closeRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }
    }

    Component {
        id: splitFaceComp

        SplitFace {
            anchors.fill: parent
            revealed: root.isOpen
            editMode: root.editMode
            settingsOpen: root.settingsOpen
            greetingText: root.greetingText
            formattedUsername: root.formattedUsername
            uptimeString: MatusSystemService.uptimeString
            onEditModeToggled: root.editModeToggled()
            onCloseRequested: root.closeRequested()
            onDispatchAfterCloseRequested: fn => root.dispatchAfterCloseRequested(fn)
        }
    }

    // Shared uptime badge pill used across Hero, Headline, and Split faces
    component UptimePill: Rectangle {
        id: uptimeRoot

        required property string uptimeString
        property color pillColor: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
        property color textColor: Theming.surfaceVariantOn
        property int textWeight: MatusText.Weight.Regular
        property real verticalPad: Math.round(6 * Theming.paddingMultiplier)
        property var textFeatures: ({})

        radius: height / 2
        color: uptimeRoot.pillColor
        implicitWidth: uptimeRow.implicitWidth + Theming.spacingMd
        implicitHeight: uptimeRow.implicitHeight + uptimeRoot.verticalPad

        RowLayout {
            id: uptimeRow

            anchors.centerIn: parent
            spacing: Math.round(6 * Theming.spacingMultiplier)

            Rectangle {
                width: Math.round(6 * Theming.paddingMultiplier)
                height: width
                radius: width / 2
                color: Theming.primary
            }

            MatusText {
                text: "Up • " + uptimeRoot.uptimeString
                size: Theming.fontSizeSmall
                weight: uptimeRoot.textWeight
                color: uptimeRoot.textColor
            }
        }
    }

    // Shared user avatar with edit-mode badge
    component HeaderAvatar: Item {
        id: avatarRoot

        required property real size
        required property bool editMode
        required property int ringWidth
        property var shape: MaterialShape.Shape.Circle

        implicitWidth: size
        implicitHeight: size

        MaterialShape {
            anchors.fill: parent
            shape: avatarRoot.shape
            color: Theming.surfaceContainer
        }

        ClippingMaterialShape {
            anchors.fill: parent
            anchors.margins: avatarRoot.ringWidth
            shape: avatarRoot.shape
            color: Theming.primaryContainer

            Image {
                id: faceImage

                anchors.fill: parent
                source: MatusFaceService.faceUrl
                sourceSize: Qt.size(Math.round(avatarRoot.width * (avatarRoot.Screen.devicePixelRatio || 1)), Math.round(avatarRoot.height * (avatarRoot.Screen.devicePixelRatio || 1)))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                mipmap: true
                visible: status === Image.Ready
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "account_circle"
                color: Theming.primaryContainerOn
                font.pixelSize: Theming.iconSize
                fill: 1
                visible: faceImage.status !== Image.Ready
            }
        }

        // Edit badge on avatar
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: Math.max(Math.round(12 * Theming.paddingMultiplier), Math.round(avatarRoot.size * 0.35))
            height: width
            radius: width / 2
            color: Theming.primary
            scale: avatarRoot.editMode ? 1.0 : 0.0
            opacity: avatarRoot.editMode ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on scale {
                MatusAnim {
                    type: MatusAnim.FastSpatial
                }
            }

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }

            MatusIcon {
                anchors.centerIn: parent
                text: "edit"
                color: Theming.primaryOn
                font.pixelSize: Math.round(avatarRoot.size * 0.2)
            }
        }
    }

    // One header action button; colors/shapes adapt to the face's action mode ("cookie" or "pill")
    component ActionButton: MatusIconButton {
        id: actionBtn

        required property string action
        required property string mode
        required property bool editMode
        required property bool settingsOpen
        required property real btnSize
        property bool revealed: false
        property int revealDelay: root._actionRevealDelayMs

        readonly property bool _isPill: mode === "pill"
        readonly property bool _isEditActive: action === "edit" && editMode
        readonly property color _bg: _isEditActive ? Theming.primary : _isPill ? Theming.withAlpha(Theming.primary, 0.0) : Theming.primaryContainer
        readonly property color _fg: _isEditActive ? Theming.primaryOn : _isPill ? Theming.surfaceOn : Theming.primaryContainerOn

        signal actionClicked(string action)

        iconName: action === "power" ? "power_settings_new" : action
        active: _isEditActive || (action === "settings" && settingsOpen)
        buttonSize: btnSize
        iconSize: Theming.iconSizeSm
        engage: MatusIconButton.Engage.Leap
        restShape: _isPill ? MaterialShape.Shape.Circle : MaterialShape.Shape.Cookie9Sided
        morphShape: MaterialShape.Shape.Cookie9Sided
        bgColor: _bg
        iconColor: _fg
        hoverColor: Theming.primary
        hoverIconColor: Theming.primaryOn
        rippleColor: Theming.primaryOn
        onClicked: actionClicked(action)
        onRevealedChanged: {
            if (revealed && !_isPill)
                leapRevealTimer.restart()
            else
                leapRevealTimer.stop()
        }

        Timer {
            id: leapRevealTimer

            interval: MatusMotion.scaledMs(actionBtn.revealDelay)
            onTriggered: actionBtn.triggerLeap()
        }
    }

    // The four header actions in a face-specific arrangement ("cookie" row or "pill" container)
    component HeaderActions: Item {
        id: actionsRoot

        required property bool editMode
        required property bool settingsOpen
        property bool revealed: false
        property string mode: "cookie"
        property real buttonSize: Theming.iconCircleSize
        property int revealBaseDelay: root._actionRevealDelayMs
        property color pillColor: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
        readonly property var _actions: ["edit", "settings", "lock", "power"]

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        function _dispatch(action) {
            if (action === "edit") {
                actionsRoot.editModeToggled()
            } else if (action === "settings") {
                actionsRoot.dispatchAfterCloseRequested(() => MatusOverlays.requestOverlay("hub"))
            } else if (action === "lock") {
                actionsRoot.closeRequested()
                Hyprland.dispatch("hl.dsp.global('matushell:lock')")
            } else if (action === "power") {
                actionsRoot.closeRequested()
                MatusOverlays.requestOverlay("powerMenu")
            }
        }

        implicitWidth: mode === "pill" ? segPill.implicitWidth : buttonsRow.implicitWidth
        implicitHeight: mode === "pill" ? segPill.implicitHeight : buttonsRow.implicitHeight

        // Cookie row
        Row {
            id: buttonsRow

            anchors.fill: parent
            visible: actionsRoot.mode === "cookie"
            spacing: Math.round(3 * Theming.spacingMultiplier)

            Repeater {
                model: actionsRoot._actions

                delegate: ActionButton {
                    required property string modelData
                    required property int index

                    action: modelData
                    mode: "cookie"
                    editMode: actionsRoot.editMode
                    settingsOpen: actionsRoot.settingsOpen
                    btnSize: actionsRoot.buttonSize
                    revealed: actionsRoot.revealed
                    revealDelay: actionsRoot.revealBaseDelay + index * root._actionStaggerStepMs
                    onActionClicked: a => actionsRoot._dispatch(a)
                }
            }
        }

        // Connected pill (compact and split faces)
        Rectangle {
            id: segPill

            anchors.fill: parent
            visible: actionsRoot.mode === "pill"
            radius: height / 2
            color: actionsRoot.pillColor
            implicitWidth: segRow.implicitWidth + Math.round(6 * Theming.spacingMultiplier)
            implicitHeight: segRow.implicitHeight + Math.round(6 * Theming.spacingMultiplier)

            Row {
                id: segRow

                anchors.centerIn: parent
                spacing: Math.round(4 * Theming.spacingMultiplier)

                Repeater {
                    model: actionsRoot._actions

                    delegate: ActionButton {
                        required property string modelData

                        action: modelData
                        mode: "pill"
                        editMode: actionsRoot.editMode
                        settingsOpen: actionsRoot.settingsOpen
                        btnSize: actionsRoot.buttonSize
                        onActionClicked: a => actionsRoot._dispatch(a)
                    }
                }
            }
        }
    }

    // Wallpaper banner face (original layout)
    component BannerFace: Item {
        id: bannerFace

        required property bool revealed
        required property bool editMode
        required property bool settingsOpen
        required property string greetingText
        required property string formattedUsername
        required property string uptimeString

        readonly property real _bottomBarHeight: bannerFace.height * 0.32

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        // Loader ensures the clip texture is created fresh when this face becomes visible.
        Loader {
            id: wallpaperArea

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(parent.height * 0.68)
            active: bannerFace.visible
            sourceComponent: Component {
                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theming.radius
                    color: "transparent"

                    MatusWallVisual {
                        anchors.fill: parent
                        path: MatusWallpaperService.currentPath
                    }

                    // Bottom gradient scrim for smooth visual blending into the container surface
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.round(parent.height * 0.55)
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: "transparent"
                            }

                            GradientStop {
                                position: 1.0
                                color: Theming.withAlpha(Theming.surfaceContainer, 0.95)
                            }
                        }
                    }
                }
            }
        }

        RevealAnim {
            target: wallpaperArea
            trigger: bannerFace.revealed
            fromScale: 1.04
            delayBase: 120
        }

        HeaderAvatar {
            id: bannerAvatar

            anchors.left: parent.left
            anchors.leftMargin: Theming.spacingMd
            anchors.top: wallpaperArea.bottom
            anchors.topMargin: -Math.round(52 * Theming.paddingMultiplier) / 2
            size: Math.round(52 * Theming.paddingMultiplier)
            ringWidth: Math.round(3 * Theming.paddingMultiplier)
            shape: MaterialShape.Shape.Clover8Leaf
            editMode: bannerFace.editMode

            transform: Translate {
                id: bannerAvatarSlide
            }
        }

        RevealAnim {
            target: bannerAvatar
            trigger: bannerFace.revealed
            slide: bannerAvatarSlide
            vertical: true
            offset: Math.round(12 * Theming.spacingMultiplier)
            fromScale: 0.72
            delayBase: 170
        }

        // Greeting & uptime column
        ColumnLayout {
            id: bannerGreetCol

            anchors.left: parent.left
            anchors.leftMargin: Theming.spacingMd + Math.round(52 * Theming.paddingMultiplier) + Theming.spacingSm
            anchors.right: actions.left
            anchors.rightMargin: Theming.spacingSm
            y: wallpaperArea.height + (bannerFace._bottomBarHeight - height) / 2
            spacing: -Math.round(4 * Theming.fontMultiplier)

            transform: Translate {
                id: bannerGreetSlide
            }

            MatusText {
                Layout.fillWidth: true
                text: bannerFace.greetingText + " " + bannerFace.formattedUsername
                size: Theming.fontSizeNormal
                weight: MatusText.Weight.DemiBold
                color: Theming.surfaceOn
                elide: Text.ElideRight
            }

            MatusText {
                Layout.fillWidth: true
                text: "Up • " + bannerFace.uptimeString
                size: Theming.fontSizeSmall
                color: Theming.surfaceVariantOn
                elide: Text.ElideRight
            }
        }

        RevealAnim {
            target: bannerGreetCol
            trigger: bannerFace.revealed
            slide: bannerGreetSlide
            offset: -Math.round(10 * Theming.spacingMultiplier)
            delayBase: 210
        }

        HeaderActions {
            id: actions

            anchors.right: parent.right
            anchors.rightMargin: Theming.spacingSm
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (bannerFace._bottomBarHeight - implicitHeight) / 2
            mode: "cookie"
            revealed: bannerFace.revealed
            revealBaseDelay: 250
            editMode: bannerFace.editMode
            settingsOpen: bannerFace.settingsOpen
            onEditModeToggled: bannerFace.editModeToggled()
            onCloseRequested: bannerFace.closeRequested()
            onDispatchAfterCloseRequested: fn => bannerFace.dispatchAfterCloseRequested(fn)

            transform: Translate {
                id: bannerActionsSlide
            }
        }

        RevealAnim {
            target: actions
            trigger: bannerFace.revealed
            slide: bannerActionsSlide
            offset: Math.round(10 * Theming.spacingMultiplier)
            fromScale: 0.9
            delayBase: 240
        }
    }

    // Twin-pill compact row: identity capsule left, connected action pill right
    component CompactFace: Item {
        id: compactFace

        required property bool revealed
        required property bool editMode
        required property bool settingsOpen
        required property string greetingText
        required property string formattedUsername
        required property string uptimeString

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        RowLayout {
            id: compactRow

            anchors.fill: parent
            anchors.leftMargin: Theming.spacingSm
            anchors.rightMargin: Theming.spacingSm
            spacing: Theming.spacingSm

            // Left identity pill: hugs avatar + greeting naturally; spacer takes remaining gap
            Rectangle {
                id: compactIdentityPill

                Layout.preferredWidth: compactAvatar.width + compactGreet.implicitWidth + Theming.spacingSm + Math.round(19 * Theming.paddingMultiplier)
                Layout.maximumWidth: Math.max(0, compactRow.width - compactActions.implicitWidth - Theming.spacingSm * 3)
                implicitHeight: Math.round(42 * Theming.paddingMultiplier)
                radius: height / 2
                color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

                transform: Translate {
                    id: compactPillSlide
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(5 * Theming.paddingMultiplier)
                    anchors.rightMargin: Math.round(14 * Theming.paddingMultiplier)
                    spacing: Theming.spacingSm

                    HeaderAvatar {
                        id: compactAvatar

                        size: Math.round(32 * Theming.paddingMultiplier)
                        ringWidth: 0
                        shape: MaterialShape.Shape.Clover8Leaf
                        editMode: compactFace.editMode
                    }

                    MatusText {
                        id: compactGreet

                        Layout.fillWidth: true
                        text: compactFace.greetingText.replace(/,$/, "")
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.DemiBold
                        color: Theming.surfaceOn
                        elide: Text.ElideRight
                    }
                }
            }

            RevealAnim {
                target: compactIdentityPill
                trigger: compactFace.revealed
                slide: compactPillSlide
                offset: -Math.round(12 * Theming.spacingMultiplier)
                delayBase: 140
            }

            Item {
                Layout.fillWidth: true
            }

            // Right action pill
            HeaderActions {
                id: compactActions

                mode: "pill"
                buttonSize: Math.round(30 * Theming.paddingMultiplier)
                editMode: compactFace.editMode
                settingsOpen: compactFace.settingsOpen
                onEditModeToggled: compactFace.editModeToggled()
                onCloseRequested: compactFace.closeRequested()
                onDispatchAfterCloseRequested: fn => compactFace.dispatchAfterCloseRequested(fn)

                transform: Translate {
                    id: compactActionsSlide
                }
            }

            RevealAnim {
                target: compactActions
                trigger: compactFace.revealed
                slide: compactActionsSlide
                offset: Math.round(12 * Theming.spacingMultiplier)
                delayBase: 190
            }
        }
    }

    // Full-bleed wallpaper poster with floating uptime/action bar and bottom identity dock
    component HeroFace: Item {
        id: heroFace

        required property bool revealed
        required property bool editMode
        required property bool settingsOpen
        required property string greetingText
        required property string formattedUsername
        required property string uptimeString

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        // Full-bleed wallpaper with bottom scrim (Loader so clip texture is created fresh when visible)
        Loader {
            id: heroWallpaper

            anchors.fill: parent
            active: heroFace.visible
            sourceComponent: Component {
                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theming.radius
                    color: "transparent"

                    MatusWallVisual {
                        anchors.fill: parent
                        path: MatusWallpaperService.currentPath
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: Theming.withAlpha(Theming.surfaceContainer, Theming.opacityPress)
                            }

                            GradientStop {
                                position: 0.45
                                color: Theming.withAlpha(Theming.surfaceContainer, Theming.opacityScrimModal)
                            }

                            GradientStop {
                                position: 1.0
                                color: Theming.withAlpha(Theming.surfaceContainer, Theming.opacityNearFull)
                            }
                        }
                    }
                }
            }
        }

        RevealAnim {
            target: heroWallpaper
            trigger: heroFace.revealed
            fromScale: 1.04
            delayBase: 120
        }

        // Top floating row: uptime pill left, cookie actions right
        RowLayout {
            id: heroTopRow

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theming.spacingMd
            spacing: Theming.spacingSm

            transform: Translate {
                id: heroTopSlide
            }

            UptimePill {
                uptimeString: heroFace.uptimeString
                verticalPad: Math.round(8 * Theming.paddingMultiplier)
                textColor: Theming.surfaceOn
                textWeight: MatusText.Weight.Medium
            }

            Item {
                Layout.fillWidth: true
            }

            HeaderActions {
                mode: "cookie"
                revealed: heroFace.revealed
                revealBaseDelay: root._revealStep4Ms
                buttonSize: Math.round(32 * Theming.paddingMultiplier)
                editMode: heroFace.editMode
                settingsOpen: heroFace.settingsOpen
                onEditModeToggled: heroFace.editModeToggled()
                onCloseRequested: heroFace.closeRequested()
                onDispatchAfterCloseRequested: fn => heroFace.dispatchAfterCloseRequested(fn)
            }
        }

        RevealAnim {
            target: heroTopRow
            trigger: heroFace.revealed
            slide: heroTopSlide
            vertical: true
            offset: -Math.round(10 * Theming.spacingMultiplier)
            delayBase: 170
        }

        // Bottom identity dock
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theming.spacingMd
            spacing: Theming.spacingMd

            HeaderAvatar {
                id: heroAvatar

                size: Math.round(52 * Theming.paddingMultiplier)
                ringWidth: Math.round(2 * Theming.paddingMultiplier)
                shape: MaterialShape.Shape.Cookie9Sided
                editMode: heroFace.editMode

                transform: Translate {
                    id: heroAvatarSlide
                }
            }

            RevealAnim {
                target: heroAvatar
                trigger: heroFace.revealed
                slide: heroAvatarSlide
                vertical: true
                offset: Math.round(12 * Theming.spacingMultiplier)
                fromScale: 0.75
                delayBase: 200
            }

            ColumnLayout {
                id: heroGreetCol

                Layout.fillWidth: true
                spacing: -Math.round(2 * Theming.fontMultiplier)

                transform: Translate {
                    id: heroGreetSlide
                }

                MatusText {
                    Layout.fillWidth: true
                    text: heroFace.greetingText
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Medium
                    color: Theming.surfaceVariantOn
                    elide: Text.ElideRight
                }

                MatusText {
                    Layout.fillWidth: true
                    text: heroFace.formattedUsername
                    size: Theming.fontSizeLarger
                    weight: MatusText.Weight.DemiBold
                    color: Theming.surfaceOn
                    elide: Text.ElideRight
                }
            }

            RevealAnim {
                target: heroGreetCol
                trigger: heroFace.revealed
                slide: heroGreetSlide
                offset: -Math.round(10 * Theming.spacingMultiplier)
                delayBase: 240
            }
        }
    }

    // Atmospheric typographic header: subtle shape watermark, top uptime + actions, full-width bold greeting
    component HeadlineFace: Item {
        id: headlineFace

        required property bool revealed
        required property bool editMode
        required property bool settingsOpen
        required property string greetingText
        required property string formattedUsername
        required property string uptimeString

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        // Fixed-size ClippingRectangle avoids FBO reallocation while header animates height.
        Item {
            anchors.fill: parent
            clip: true

            ClippingRectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.ceil(headlineWatermark.width * 0.65)
                height: Math.ceil(headlineWatermark.height * 0.78)
                color: "transparent"
                bottomRightRadius: Theming.radius

                MaterialShape {
                    id: headlineWatermark

                    width: Math.round(190 * Theming.paddingMultiplier)
                    height: width
                    x: parent.width - width * 0.45
                    y: parent.height - height * 0.58
                    shape: MaterialShape.Shape.SoftBurst
                    color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)
                    rotation: 18
                }
            }

            RevealAnim {
                target: headlineWatermark
                trigger: headlineFace.revealed
                fromScale: 0.8
                delayBase: 130
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theming.spacingMd
            spacing: Theming.spacingSm

            // Top utility row: uptime chip left, cookie actions right (no avatar)
            RowLayout {
                id: headlineTopRow

                Layout.fillWidth: true
                spacing: Theming.spacingSm

                transform: Translate {
                    id: headlineTopSlide
                }

                UptimePill {
                    uptimeString: headlineFace.uptimeString
                }

                Item {
                    Layout.fillWidth: true
                }

                HeaderActions {
                    mode: "cookie"
                    revealed: headlineFace.revealed
                    revealBaseDelay: root._revealStep4Ms
                    buttonSize: Math.round(32 * Theming.paddingMultiplier)
                    editMode: headlineFace.editMode
                    settingsOpen: headlineFace.settingsOpen
                    onEditModeToggled: headlineFace.editModeToggled()
                    onCloseRequested: headlineFace.closeRequested()
                    onDispatchAfterCloseRequested: fn => headlineFace.dispatchAfterCloseRequested(fn)
                }
            }

            RevealAnim {
                target: headlineTopRow
                trigger: headlineFace.revealed
                slide: headlineTopSlide
                vertical: true
                offset: -Math.round(8 * Theming.spacingMultiplier)
                delayBase: 170
            }

            Item {
                Layout.fillHeight: true
            }

            // Expressive typographic lockup (variable-font slant & weight)
            ColumnLayout {
                id: headlineGreet

                Layout.fillWidth: true
                spacing: -Math.round(4 * Theming.fontMultiplier)

                transform: Translate {
                    id: headlineGreetSlide
                }

                MatusText {
                    Layout.fillWidth: true
                    text: headlineFace.greetingText.replace(/,$/, "").toUpperCase()
                    size: Theming.fontSizeSmall
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    elide: Text.ElideRight
                    axes: ({
                            "wght": 700,
                            "wdth": 110,
                            "slnt": -6
                        })
                }

                MatusText {
                    Layout.fillWidth: true
                    text: headlineFace.formattedUsername
                    size: Math.round(28 * Theming.fontMultiplier)
                    color: Theming.primary
                    elide: Text.ElideRight
                    axes: ({
                            "wght": 800,
                            "wdth": 100,
                            "slnt": -10
                        })
                }
            }

            RevealAnim {
                target: headlineGreet
                trigger: headlineFace.revealed
                slide: headlineGreetSlide
                vertical: true
                offset: Math.round(12 * Theming.spacingMultiplier)
                delayBase: 220
            }
        }
    }

    // Side-by-side split: wallpaper portrait tile left, tonal identity & pill-actions card right
    component SplitFace: Item {
        id: splitFace

        required property bool revealed
        required property bool editMode
        required property bool settingsOpen
        required property string greetingText
        required property string formattedUsername
        required property string uptimeString

        readonly property real _innerRadius: Math.max(Theming.radiusSm, Theming.radius - Theming.spacingSm)

        signal editModeToggled
        signal closeRequested
        signal dispatchAfterCloseRequested(var actionFn)

        RowLayout {
            anchors.fill: parent
            anchors.margins: Theming.spacingSm
            spacing: Theming.spacingSm

            // Left wallpaper portrait tile (no avatar)
            Loader {
                id: splitWallpaper

                Layout.preferredWidth: Math.round(splitFace.width * 0.36)
                Layout.fillHeight: true
                active: splitFace.visible
                sourceComponent: Component {
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: splitFace._innerRadius
                        color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

                        MatusWallVisual {
                            anchors.fill: parent
                            path: MatusWallpaperService.currentPath
                        }
                    }
                }

                transform: Translate {
                    id: splitWallSlide
                }
            }

            RevealAnim {
                target: splitWallpaper
                trigger: splitFace.revealed
                slide: splitWallSlide
                offset: -Math.round(12 * Theming.spacingMultiplier)
                fromScale: 0.94
                delayBase: 130
            }

            // Right tonal identity + action pill card
            Rectangle {
                id: splitRightCard

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: splitFace._innerRadius
                color: Theming.withAlpha(Theming.surfaceContainerHigh, MatusConfig.appearance.layerTransparency)

                transform: Translate {
                    id: splitCardSlide
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theming.spacingMd
                    spacing: Math.round(4 * Theming.spacingMultiplier)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: -Math.round(4 * Theming.fontMultiplier)

                        MatusText {
                            Layout.fillWidth: true
                            text: splitFace.greetingText.replace(/,$/, "").toUpperCase()
                            size: Theming.fontSizeSmall
                            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                            elide: Text.ElideRight
                            axes: ({
                                    "wght": 700,
                                    "wdth": 115,
                                    "slnt": -6
                                })
                        }

                        MatusText {
                            Layout.fillWidth: true
                            text: splitFace.formattedUsername
                            size: Math.round(30 * Theming.fontMultiplier)
                            color: Theming.primary
                            elide: Text.ElideRight
                            axes: ({
                                    "wght": 800,
                                    "wdth": 100,
                                    "slnt": -10,
                                    "ROND": 100
                                })
                        }
                    }

                    // Compact uptime badge
                    UptimePill {
                        uptimeString: splitFace.uptimeString
                        pillColor: Theming.withAlpha(Theming.surfaceContainer, MatusConfig.appearance.layerTransparency)
                        verticalPad: Math.round(4 * Theming.paddingMultiplier)
                        textFeatures: ({
                                "tnum": 1
                            })
                    }

                    Item {
                        Layout.fillHeight: true
                    }

                    HeaderActions {
                        id: splitActions

                        Layout.alignment: Qt.AlignRight
                        mode: "pill"
                        pillColor: Theming.withAlpha(Theming.surfaceContainerHighest, MatusConfig.appearance.layerTransparency)
                        buttonSize: Math.round(30 * Theming.paddingMultiplier)
                        editMode: splitFace.editMode
                        settingsOpen: splitFace.settingsOpen
                        onEditModeToggled: splitFace.editModeToggled()
                        onCloseRequested: splitFace.closeRequested()
                        onDispatchAfterCloseRequested: fn => splitFace.dispatchAfterCloseRequested(fn)

                        transform: Translate {
                            id: splitActionsSlide
                        }
                    }

                    RevealAnim {
                        target: splitActions
                        trigger: splitFace.revealed
                        slide: splitActionsSlide
                        vertical: true
                        offset: Math.round(8 * Theming.spacingMultiplier)
                        delayBase: 230
                    }
                }
            }

            RevealAnim {
                target: splitRightCard
                trigger: splitFace.revealed
                slide: splitCardSlide
                offset: Math.round(12 * Theming.spacingMultiplier)
                fromScale: 0.96
                delayBase: 170
            }
        }
    }
}

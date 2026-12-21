pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual
import qs.Modules.Background.BackgroundWidgets.Components

// User profile card widget across 1x2, 2x2, and 2x3 layouts
BackgroundWidgetRoot {
    id: root

    property string sizeMode: "2x2"
    property string style: "material"
    // Catalog previews: hide real avatar, identity, and wallpaper behind placeholders
    property bool preview: false

    readonly property bool isMaterial: root.style === "material"
    readonly property bool isBlur: root.style === "blur"
    readonly property bool isGlass: root.style === "glass"

    readonly property string username: root.preview ? "username" : MatusSystemService.username || "User"
    readonly property string hostname: root.preview ? "" : MatusSystemService.hostname || ""
    readonly property string avatarSource: root.preview ? "" : MatusFaceService.faceUrl
    readonly property string wallpaperSource: root.preview ? "" : MatusWallpaperService.stillImageUrl

    readonly property real screenWidth: root.Window.window ? root.Window.window.width : Screen.width

    readonly property real screenHeight: root.Window.window ? root.Window.window.height : Screen.height

    readonly property string greetingIcon: {
        const h = clock.date.getHours()
        if (h >= 5 && h < 12)
            return "wb_sunny"
        if (h >= 12 && h < 18)
            return "wb_twilight"
        return "nights_stay"
    }

    readonly property string greetingText: {
        const h = clock.date.getHours()
        if (h >= 5 && h < 12)
            return "Good Morning"
        if (h >= 12 && h < 18)
            return "Good Afternoon"
        return "Good Evening"
    }

    readonly property string todayString: "Today • " + clock.date.toLocaleDateString(Qt.locale(), "dddd, d MMM")

    readonly property var quip: {
        const desc = (MatusWeatherService.description || "").toLowerCase()
        if (desc.includes("rain") || desc.includes("drizzle") || desc.includes("shower"))
            return {
                "text": "Raining, grab a warm drink",
                "icon": "coffee"
            }
        if (desc.includes("clear") || desc.includes("sun"))
            return {
                "text": "Clear skies, good day to touch grass",
                "icon": "eco"
            }
        if (desc.includes("cloud") || desc.includes("overcast") || desc.includes("fog") || desc.includes("mist"))
            return {
                "text": "A bit cloudy outside today",
                "icon": "cloud"
            }
        if (desc.includes("snow") || desc.includes("sleet") || desc.includes("flurr") || desc.includes("ice"))
            return {
                "text": "Snowing outside, stay cozy",
                "icon": "ac_unit"
            }
        if (desc.includes("thunder") || desc.includes("storm") || desc.includes("lightning"))
            return {
                "text": "Thunderstorm outside",
                "icon": "thunderstorm"
            }
        return {
            "text": MatusWeatherService.description ? MatusWeatherService.description : "Have a productive day",
            "icon": MatusWeatherService.iconName ? MatusWeatherService.iconName : "auto_awesome"
        }
    }

    readonly property int uptimeMinutesTotal: Math.max(0, Math.floor((clock.date.getTime() - MatusSystemService.bootTimeMs) / 60000))

    readonly property int uptimeDays: Math.floor(root.uptimeMinutesTotal / 1440)

    readonly property int uptimeHours: Math.floor((root.uptimeMinutesTotal % 1440) / 60)

    readonly property int uptimeMinutes: root.uptimeMinutesTotal % 60

    readonly property string compactUptime: {
        if (root.uptimeDays > 0)
            return root.uptimeDays + "d " + root.uptimeHours + "h"
        if (root.uptimeHours > 0)
            return root.uptimeHours + "h " + root.uptimeMinutes + "m"
        return root.uptimeMinutes + "m"
    }

    readonly property real cardSpacing: 12

    readonly property real singleWidth: 132

    readonly property real cardHeight: 128

    readonly property real doubleCardHeight: Math.round(root.cardHeight * 2 + root.cardSpacing)

    readonly property real cornerRadius: 26

    readonly property real snapWidth2: root.singleWidth * 2 + root.cardSpacing

    readonly property real snapWidth3: root.singleWidth * 3 + root.cardSpacing * 2

    readonly property color onSurface: root.isMaterial ? Theming.primaryContainerOn : Theming.surfaceOn

    readonly property real dimOpacity: 0.65

    // Hairline card chrome — glass only (material and blur have zero borders)
    readonly property real cardBorderWidth: root.isGlass ? 1 : 0

    readonly property color cardBorderColor: Theming.withAlpha(root.onSurface, 0.12)

    // Shared surface & chip fills
    readonly property color chipFill: root.isMaterial ? Theming.withAlpha(Theming.primaryContainerOn, 0.08) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.16) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.75))

    readonly property color iconBtnBg: root.isMaterial ? Theming.withAlpha(Theming.primaryContainerOn, 0.10) : (root.isBlur ? Theming.withAlpha("#ffffff", 0.18) : Theming.withAlpha(Theming.surfaceContainerHigh, 0.85))

    readonly property color iconBtnOn: root.onSurface

    readonly property color dividerColor: root.isMaterial ? Theming.withAlpha(Theming.primaryContainerOn, 0.15) : Theming.withAlpha(root.onSurface, 0.12)

    // Lock pill button tokens: primary fill in every style (hover/press follow the CalendarWidget primary-button pattern)
    readonly property color lockBtnFillIdle: Theming.primary

    readonly property color lockBtnFillHover: Theming.withAlpha(Theming.primary, 0.90)

    readonly property color lockBtnFillPress: Theming.mix(Theming.primary, Theming.primaryOn, 0.75)

    readonly property color lockBtnOn: Theming.primaryOn

    readonly property real targetWidth: {
        switch (root.sizeMode) {
        case "1x2":
        case "2x2":
            return root.snapWidth2
        case "2x3":
        default:
            return root.snapWidth3
        }
    }

    readonly property real targetHeight: {
        switch (root.sizeMode) {
        case "1x2":
            return root.cardHeight
        case "2x2":
        case "2x3":
        default:
            return root.doubleCardHeight
        }
    }

    property real widgetWidth: targetWidth

    property real widgetHeight: targetHeight

    function lockNow() {
        Hyprland.dispatch("hl.dsp.global('matushell:lock')")
    }

    implicitWidth: widgetWidth
    implicitHeight: widgetHeight
    width: implicitWidth
    height: implicitHeight
    state: root.sizeMode

    states: [
        State {
            name: "1x2"

            PropertyChanges {
                target: root
                widgetWidth: root.snapWidth2
                widgetHeight: root.cardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: oneByTwoContent
            }
        },
        State {
            name: "2x2"

            PropertyChanges {
                target: root
                widgetWidth: root.snapWidth2
                widgetHeight: root.doubleCardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: twoByTwoContent
            }
        },
        State {
            name: "2x3"

            PropertyChanges {
                target: root
                widgetWidth: root.snapWidth3
                widgetHeight: root.doubleCardHeight
            }

            PropertyChanges {
                target: contentLoader
                sourceComponent: twoByThreeContent
            }
        }
    ]

    Behavior on widgetWidth {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    Behavior on widgetHeight {
        NumberAnimation {
            duration: MatusMotion.durationDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: MatusMotion.curveDefaultSpatial
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Style backdrop: ambient wallpaper (glass), flat M3 surface (material) or live dither blur (blur)
    Loader {
        anchors.fill: parent
        sourceComponent: root.isMaterial ? materialBackdrop : (root.isBlur ? blurBackdrop : glassBackdrop)
    }

    // Shared content loader, driven by root.state
    Loader {
        id: contentLoader

        anchors.fill: parent
        sourceComponent: twoByTwoContent
    }

    // Glass: ambient blurred wallpaper + tint + glare specular
    Component {
        id: glassBackdrop

        ClippingRectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.surfaceContainer

            Image {
                id: bgSource

                anchors.fill: parent
                source: root.wallpaperSource
                sourceSize: Qt.size(Math.round(480 * root.renderScale), Math.round(240 * root.renderScale))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: bgSource
                blurEnabled: true
                blur: 1.0
                saturation: 0.25
                brightness: -0.20
                visible: root.wallpaperSource !== ""
                opacity: 0.65
            }

            Rectangle {
                anchors.fill: parent
                color: Theming.withAlpha(Theming.surfaceContainer, root.wallpaperSource !== "" ? 0.70 : 0.95)
                radius: root.cornerRadius
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                border.width: root.cardBorderWidth
                border.color: Theming.withAlpha(Theming.primary, 0.18)
                gradient: Gradient {
                    orientation: Gradient.Vertical

                    GradientStop {
                        position: 0.0
                        color: Theming.withAlpha("#ffffff", 0.16)
                    }

                    GradientStop {
                        position: 0.4
                        color: Theming.withAlpha("#ffffff", 0.02)
                    }

                    GradientStop {
                        position: 1.0
                        color: Theming.withAlpha("#000000", 0.35)
                    }
                }
            }
        }
    }

    // Material: flat M3 surface, zero borders/glare
    Component {
        id: materialBackdrop

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: Theming.primaryContainer
        }
    }

    // Blur: real-time bokeh dither blur aligned to the wallpaper under the widget
    Component {
        id: blurBackdrop

        Item {
            anchors.fill: parent

            MatusDitherBlur {
                anchors.fill: parent
                cornerRadius: root.cornerRadius
                rimGlow: 0
                canvasX: root.visualCanvasX
                canvasY: root.visualCanvasY
                screenWidth: root.screenWidth
                screenHeight: root.screenHeight
                visualScale: root.effectiveScale
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: Theming.withAlpha("#ffffff", 0.12)
            }
        }
    }

    Component {
        id: oneByTwoContent

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            // Avatar Squircle Thumbnail
            MatusSupersampled {
                Layout.preferredWidth: 88
                Layout.preferredHeight: 88
                Layout.alignment: Qt.AlignVCenter
                renderScale: root.renderScale

                MatusMaskedImage {
                    anchors.fill: parent
                    radius: Math.round(18 * root.renderScale)
                    color: Theming.secondaryContainer
                    source: root.avatarSource
                    sourceSize: Qt.size(Math.ceil(Math.max(1, parent.width) * 2), Math.ceil(Math.max(1, parent.height) * 2))
                    fallbackIcon: "person"
                    fallbackIconColor: Theming.secondaryContainerOn
                    fallbackIconSize: Math.round(34 * root.renderScale)
                }
            }

            // Greeting & Metadata Column
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                // Time of day badge row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    MatusIcon {
                        font.pixelSize: 14
                        text: root.greetingIcon
                        color: Theming.primary
                    }

                    MatusText {
                        text: root.greetingText
                        size: Theming.fontSizeSmaller
                        weight: MatusText.Weight.Medium
                        color: Theming.primary
                    }
                }

                // Username header
                MatusText {
                    Layout.fillWidth: true
                    text: "Hi, " + root.username + "!"
                    size: Theming.fontSizeLarge
                    weight: MatusText.Weight.DemiBold
                    color: root.onSurface
                    elide: Text.ElideRight
                }

                // Localized date subtitle
                MatusText {
                    Layout.fillWidth: true
                    text: root.todayString
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Regular
                    color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                    elide: Text.ElideRight
                }

                Item {
                    Layout.fillHeight: true
                }

                // Bottom session shortcuts row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Compact uptime chip
                    Rectangle {
                        Layout.maximumWidth: 100
                        implicitHeight: 28
                        implicitWidth: uptimeRow.implicitWidth + 10
                        radius: height / 2
                        color: root.chipFill
                        border.width: root.cardBorderWidth
                        border.color: root.cardBorderColor

                        RowLayout {
                            id: uptimeRow

                            anchors.centerIn: parent
                            spacing: 4

                            MatusIcon {
                                font.pixelSize: 12
                                text: "schedule"
                                color: Theming.withAlpha(root.onSurface, 0.70)
                            }

                            MatusText {
                                text: "Up " + root.compactUptime
                                size: Theming.fontSizeSmaller
                                weight: MatusText.Weight.Regular
                                color: Theming.withAlpha(root.onSurface, 0.70)
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Lock button: primary fill like the pill in 2x2/2x3
                    MatusIconButton {
                        iconName: "lock"
                        buttonSize: 28
                        iconSize: 14
                        engage: MatusIconButton.Engage.Leap
                        morphShape: MaterialShape.Shape.Cookie9Sided
                        bgColor: root.lockBtnFillIdle
                        hoverColor: root.lockBtnFillHover
                        iconColor: root.lockBtnOn
                        hoverIconColor: root.lockBtnOn
                        rippleColor: root.lockBtnOn
                        onClicked: root.lockNow()
                    }
                }
            }
        }
    }

    Component {
        id: twoByTwoContent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Top Hero Wallpaper Banner (92px) — without redundant top settings button
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 92

                // Clipped Wallpaper Banner Image
                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Math.round(16 * root.renderScale)
                        color: Theming.secondaryContainer

                        Image {
                            anchors.fill: parent
                            source: root.preview ? "" : root.wallpaperSource
                            sourceSize: Qt.size(Math.ceil(Math.max(1, parent.width) * 2), Math.ceil(Math.max(1, parent.height) * 2))
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            visible: !root.preview && root.wallpaperSource !== ""
                        }

                        // Catalog previews: watermark slot instead of the wallpaper banner
                        MaterialWatermark {
                            anchors.centerIn: parent
                            scale: 0.62
                            color: Theming.withAlpha(Theming.secondaryContainerOn, 0.35)
                            visible: root.preview
                        }
                    }
                }

                // Floating circular avatar
                MatusSupersampled {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 10
                    anchors.bottomMargin: -14
                    width: 64
                    height: width
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theming.secondaryContainer
                        source: root.avatarSource
                        sourceSize: Qt.size(Math.ceil(Math.max(1, parent.width) * 2), Math.ceil(Math.max(1, parent.height) * 2))
                        fallbackIcon: "person"
                        fallbackIconColor: Theming.secondaryContainerOn
                        fallbackIconSize: Math.round(28 * root.renderScale)
                    }
                }
            }

            // Spacing offset for overlapping avatar
            Item {
                Layout.preferredHeight: 8
            }

            // User Identity Info Column
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MatusText {
                        text: root.username
                        size: Theming.fontSizeLarge
                        weight: MatusText.Weight.DemiBold
                        color: root.onSurface
                        elide: Text.ElideRight
                    }

                    // Hostname chip
                    Rectangle {
                        implicitHeight: 18
                        implicitWidth: hostText.implicitWidth + 8
                        radius: height / 2
                        color: Theming.withAlpha(Theming.primary, 0.15)
                        visible: root.hostname !== ""

                        MatusText {
                            id: hostText

                            anchors.centerIn: parent
                            text: "@" + root.hostname
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Medium
                            color: Theming.primary
                        }
                    }
                }

                MatusText {
                    Layout.fillWidth: true
                    text: "Up • " + MatusSystemService.uptimeString
                    size: Theming.fontSizeSmall
                    weight: MatusText.Weight.Regular
                    color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                    elide: Text.ElideRight
                }
            }

            // Weather Glance Chip
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 28
                radius: 8
                color: root.chipFill
                border.width: root.cardBorderWidth
                border.color: root.cardBorderColor

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    MatusIcon {
                        font.pixelSize: 14
                        text: root.quip.icon
                        color: Theming.primary
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.quip.text
                        size: Theming.fontSizeSmallie
                        weight: MatusText.Weight.Regular
                        color: root.onSurface
                        opacity: 0.85
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            }

            // Action Buttons Deck Row (Lock, Settings, Power)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                UserLockPillButton {
                    Layout.fillWidth: true
                    buttonHeight: 36
                    onClicked: root.lockNow()
                }

                MatusIconButton {
                    iconName: "settings"
                    buttonSize: 36
                    iconSize: 17
                    engage: MatusIconButton.Engage.Leap
                    morphShape: MaterialShape.Shape.Cookie9Sided
                    bgColor: root.iconBtnBg
                    hoverColor: Theming.primary
                    iconColor: root.iconBtnOn
                    hoverIconColor: Theming.primaryOn
                    rippleColor: Theming.primary
                    onClicked: MatusOverlays.requestOverlay("hub")
                }

                MatusIconButton {
                    iconName: "power_settings_new"
                    buttonSize: 36
                    iconSize: 17
                    engage: MatusIconButton.Engage.Leap
                    morphShape: MaterialShape.Shape.Cookie9Sided
                    bgColor: root.iconBtnBg
                    hoverColor: Theming.error
                    iconColor: root.iconBtnOn
                    hoverIconColor: Theming.errorOn
                    rippleColor: Theming.error
                    onClicked: MatusOverlays.requestOverlay("powerMenu")
                }
            }
        }
    }

    Component {
        id: twoByThreeContent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8

            // Top Hero Wallpaper Banner (112px)
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 112

                // Clipped Wallpaper Banner Image
                MatusSupersampled {
                    anchors.fill: parent
                    renderScale: root.renderScale

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Math.round(18 * root.renderScale)
                        color: Theming.secondaryContainer

                        Image {
                            anchors.fill: parent
                            source: root.preview ? "" : root.wallpaperSource
                            sourceSize: Qt.size(Math.ceil(Math.max(1, parent.width) * 2), Math.ceil(Math.max(1, parent.height) * 2))
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            visible: !root.preview && root.wallpaperSource !== ""
                        }

                        // Catalog previews: watermark slot instead of the wallpaper banner
                        MaterialWatermark {
                            anchors.centerIn: parent
                            scale: 0.75
                            color: Theming.withAlpha(Theming.secondaryContainerOn, 0.35)
                            visible: root.preview
                        }
                    }
                }

                // Top-right Settings Button
                MatusIconButton {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 8
                    iconName: "settings"
                    buttonSize: 30
                    iconSize: 16
                    engage: MatusIconButton.Engage.Leap
                    morphShape: MaterialShape.Shape.Cookie9Sided
                    bgColor: Theming.withAlpha(Theming.surface, 0.65)
                    hoverColor: Theming.primary
                    iconColor: Theming.surfaceOn
                    hoverIconColor: Theming.primaryOn
                    rippleColor: Theming.primary
                    onClicked: MatusOverlays.requestOverlay("hub")
                }

                // Floating circular avatar overlapping hero banner
                MatusSupersampled {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 14
                    anchors.bottomMargin: -16
                    width: 72
                    height: width
                    renderScale: root.renderScale

                    MatusMaskedImage {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theming.secondaryContainer
                        source: root.avatarSource
                        sourceSize: Qt.size(Math.ceil(Math.max(1, parent.width) * 2), Math.ceil(Math.max(1, parent.height) * 2))
                        fallbackIcon: "person"
                        fallbackIconColor: Theming.secondaryContainerOn
                        fallbackIconSize: Math.round(32 * root.renderScale)
                    }
                }
            }

            // Spacing offset for overlapping avatar
            Item {
                Layout.preferredHeight: 8
            }

            // Profile Info & Greeting Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        MatusText {
                            text: root.username
                            size: Theming.fontSizeLarge
                            weight: MatusText.Weight.DemiBold
                            color: root.onSurface
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            implicitHeight: 20
                            implicitWidth: hostText3.implicitWidth + 10
                            radius: height / 2
                            color: Theming.withAlpha(Theming.primary, 0.15)
                            visible: root.hostname !== ""

                            MatusText {
                                id: hostText3

                                anchors.centerIn: parent
                                text: "@" + root.hostname
                                size: Theming.fontSizeSmaller
                                weight: MatusText.Weight.Medium
                                color: Theming.primary
                            }
                        }
                    }

                    MatusText {
                        Layout.fillWidth: true
                        text: root.greetingText
                        size: Theming.fontSizeSmall
                        weight: MatusText.Weight.Regular
                        color: Theming.withAlpha(root.onSurface, root.dimOpacity)
                        elide: Text.ElideRight
                    }
                }

                // Weather Glance chip on the right
                Rectangle {
                    implicitHeight: 28
                    implicitWidth: quipRow.implicitWidth + 14
                    radius: 8
                    color: root.chipFill
                    border.width: root.cardBorderWidth
                    border.color: root.cardBorderColor

                    RowLayout {
                        id: quipRow

                        anchors.centerIn: parent
                        spacing: 6

                        MatusIcon {
                            font.pixelSize: 14
                            text: root.quip.icon
                            color: Theming.primary
                        }

                        MatusText {
                            text: root.quip.text
                            size: Theming.fontSizeSmaller
                            weight: MatusText.Weight.Regular
                            color: root.onSurface
                            opacity: 0.85
                        }
                    }
                }
            }

            // Segmented Uptime Stats & Actions Row
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // 3-Column Uptime Counters Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: root.chipFill
                    border.width: root.cardBorderWidth
                    border.color: root.cardBorderColor

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 0

                        UserStatColumn {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignCenter
                            statValue: root.uptimeDays
                            statLabel: "days"
                            statWeight: MatusText.Weight.DemiBold
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 28
                            color: root.dividerColor
                        }

                        UserStatColumn {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignCenter
                            statValue: root.uptimeHours
                            statLabel: "hours"
                            statWeight: MatusText.Weight.DemiBold
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 28
                            color: root.dividerColor
                        }

                        UserStatColumn {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignCenter
                            statValue: root.uptimeMinutes
                            statLabel: "min"
                            statWeight: MatusText.Weight.DemiBold
                        }
                    }
                }

                // Action buttons row
                RowLayout {
                    spacing: 6

                    UserLockPillButton {
                        implicitWidth: 104
                        buttonHeight: 44
                        onClicked: root.lockNow()
                    }

                    MatusIconButton {
                        iconName: "power_settings_new"
                        buttonSize: 44
                        iconSize: 19
                        engage: MatusIconButton.Engage.Leap
                        morphShape: MaterialShape.Shape.Cookie9Sided
                        bgColor: root.iconBtnBg
                        hoverColor: Theming.error
                        iconColor: root.iconBtnOn
                        hoverIconColor: Theming.errorOn
                        rippleColor: Theming.error
                        onClicked: MatusOverlays.requestOverlay("powerMenu")
                    }
                }
            }
        }
    }

    // Primary M3 lock pill button
    component UserLockPillButton: Rectangle {
        id: lockBtn

        property real buttonHeight: 36

        signal clicked

        implicitHeight: buttonHeight
        radius: height / 2
        color: root.lockBtnFillIdle
        state: lockMouseArea.containsPress ? "pressed" : (lockMouseArea.containsMouse ? "hovered" : "idle")

        states: [
            State {
                name: "idle"

                PropertyChanges {
                    target: lockBtn
                    color: root.lockBtnFillIdle
                }
            },
            State {
                name: "hovered"

                PropertyChanges {
                    target: lockBtn
                    color: root.lockBtnFillHover
                }
            },
            State {
                name: "pressed"

                PropertyChanges {
                    target: lockBtn
                    color: root.lockBtnFillPress
                }
            }
        ]

        Behavior on color {
            MatusColorAnim {
                type: MatusAnim.FastEffects
            }
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 6

            MatusIcon {
                font.pixelSize: 16
                text: "lock"
                fill: 1
                color: root.lockBtnOn
            }

            MatusText {
                text: "Lock"
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.DemiBold
                color: root.lockBtnOn
            }
        }

        MouseArea {
            id: lockMouseArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: lockBtn.clicked()
        }
    }

    // Single Stat Column (Uptime counter)
    component UserStatColumn: ColumnLayout {
        id: statCol

        property var statValue: 0
        property string statLabel: ""
        property var statWeight: MatusText.Weight.DemiBold

        spacing: 0

        MatusText {
            Layout.alignment: Qt.AlignHCenter
            text: String(statCol.statValue)
            size: Theming.fontSizeNormal
            weight: statCol.statWeight
            color: root.onSurface
        }

        MatusText {
            Layout.alignment: Qt.AlignHCenter
            text: statCol.statLabel
            size: Theming.fontSizeSmaller
            color: Theming.withAlpha(root.onSurface, root.dimOpacity)
        }
    }
}

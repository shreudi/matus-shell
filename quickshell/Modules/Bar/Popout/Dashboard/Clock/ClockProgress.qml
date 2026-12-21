pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Shapes
import qs.Components.Visual

ColumnLayout {
    id: root

    property bool isOpen: false
    property var bar: null
    readonly property int columnWidth: Math.round(300 * Theming.paddingMultiplier)
    readonly property int stripCellWidth: Math.round(5 * Theming.paddingMultiplier)
    readonly property var now: systemClock.date
    readonly property real dayFraction: (now.getHours() * 60 + now.getMinutes()) / 1440
    readonly property bool is12Hour: MatusConfig.services.clock.format.toLowerCase().indexOf("ap") !== -1
    readonly property bool uppercaseMeridiem: MatusConfig.services.clock.format.indexOf("AP") !== -1
    readonly property string hourStr: {
        const h = root.is12Hour ? (now.getHours() % 12 || 12) : now.getHours()
        return String(h).padStart(2, "0")
    }
    readonly property string minStr: String(now.getMinutes()).padStart(2, "0")
    readonly property string meridian: root.is12Hour ? (now.getHours() >= 12 ? (root.uppercaseMeridiem ? "PM" : "pm") : (root.uppercaseMeridiem ? "AM" : "am")) : ""
    readonly property var worldCities: MatusWorldClockService.cities
    property real stripReveal: 0

    function resetEntrance() {
        stripRevealAnim.stop()
        stripReveal = 0
    }

    function startEntrance() {
        stripRevealAnim.restart()
    }

    implicitWidth: columnWidth
    spacing: Theming.spacingMd

    onIsOpenChanged: {
        if (!isOpen)
            return
        resetEntrance()
        Qt.callLater(startEntrance)
    }

    Component.onCompleted: {
        if (isOpen)
            Qt.callLater(startEntrance)
    }

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    MatusServiceRef {
        service: MatusWorldClockService
        active: root.isOpen
    }

    NumberAnimation {
        id: stripRevealAnim

        target: root
        property: "stripReveal"
        from: 0
        to: 1
        duration: MatusMotion.durationLong2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: MatusMotion.curveStandard
    }

    // Day & time hero section
    RowLayout {
        Layout.preferredWidth: root.columnWidth
        Layout.preferredHeight: Math.round(185 * Theming.paddingMultiplier)
        spacing: Theming.spacingMd

        // Left capsule: time stack centered, meridian spaced below
        Rectangle {
            id: timePill

            Layout.preferredWidth: Math.round(84 * Theming.paddingMultiplier)
            Layout.fillHeight: true
            radius: Theming.radiusPill
            color: Theming.primaryContainer

            ColumnLayout {
                id: pillReadout

                anchors.fill: parent
                anchors.topMargin: Theming.panelPadding
                anchors.bottomMargin: Theming.panelPadding
                // move slightly left
                anchors.leftMargin: Theming.panelPadding - 2
                anchors.rightMargin: Theming.panelPadding + 2
                spacing: 0

                RevealAnim {
                    target: pillReadout
                    trigger: root.isOpen
                    fromScale: 0.9
                    delayBase: 60
                }

                Item {
                    Layout.fillHeight: true
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: -2

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.hourStr
                        color: Theming.primaryContainerOn
                        size: Math.round(48 * Theming.fontMultiplier)
                        axes: ({
                                "wght": 700,
                                "wdth": 100,
                                "ROND": 100,
                                "opsz": 144
                            })
                        font.features: ({
                                "tnum": 1
                            })
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.minStr
                        color: Theming.primaryContainerOn
                        size: Math.round(48 * Theming.fontMultiplier)
                        axes: ({
                                "wght": 700,
                                "wdth": 100,
                                "ROND": 100,
                                "opsz": 144
                            })
                        font.features: ({
                                "tnum": 1
                            })
                    }
                }

                Item {
                    visible: root.meridian !== ""
                    Layout.fillHeight: true
                }

                MatusText {
                    visible: root.meridian !== ""
                    Layout.alignment: Qt.AlignHCenter
                    text: root.meridian
                    color: Theming.primaryContainerOn
                    size: Theming.fontSizeHuge
                    axes: ({
                            "wght": 700,
                            "wdth": 100,
                            "ROND": 100
                        })
                    font.features: ({
                            "tnum": 1
                        })
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }

        // Right card: date, giant weekday, day progress percent, and 24h strip
        Rectangle {
            id: dayCard

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theming.radiusLg
            color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theming.panelPadding
                spacing: 0

                // Top: Full date
                MatusText {
                    id: dateText

                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(root.now, "ddd, MMM d")
                    color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold

                    transform: Translate {
                        id: dateSlide
                    }

                    RevealAnim {
                        target: dateText
                        trigger: root.isOpen
                        slide: dateSlide
                        offset: -Math.round(24 * Theming.paddingMultiplier)
                        delayBase: 110
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Center: Big weekday abbreviation
                MatusText {
                    id: weekdayText

                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(root.now, "ddd").toUpperCase()
                    color: Theming.primary
                    size: Math.round(56 * Theming.fontMultiplier)
                    axes: ({
                            "wght": 800,
                            "wdth": 100,
                            "slnt": -10
                        })

                    RevealAnim {
                        target: weekdayText
                        trigger: root.isOpen
                        fromScale: 0.9
                        delayBase: 140
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Bottom: Day percentage + 24-hour strip grouped at bottom
                ColumnLayout {
                    id: progressGroup

                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Theming.spacingSm

                    RevealAnim {
                        target: progressGroup
                        trigger: root.isOpen
                        delayBase: 170
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(root.dayFraction * 100) + "%"
                        color: Theming.withAlpha(Theming.surfaceOn, 0.75)
                        size: Theming.fontSizeNormal
                        weight: MatusText.Weight.DemiBold
                    }

                    // 24-hour segment strip
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Theming.spacingXs

                        Repeater {
                            model: 24

                            delegate: Rectangle {
                                id: stripCell

                                required property int index

                                readonly property bool isPast: index < root.now.getHours()
                                readonly property bool isNow: index === root.now.getHours()

                                Layout.preferredWidth: root.stripCellWidth
                                Layout.preferredHeight: Math.round(6 * Theming.paddingMultiplier)
                                radius: height / 2
                                color: isNow ? Theming.tertiary : isPast ? Theming.primary : Theming.withAlpha(Theming.surfaceOn, Theming.opacityHover)
                                opacity: (index + 1) <= Math.ceil(root.stripReveal * 24) ? 1 : 0
                                visible: opacity > 0

                                SequentialAnimation on scale {
                                    running: root.isOpen && stripCell.isNow
                                    loops: Animation.Infinite
                                    alwaysRunToEnd: true

                                    NumberAnimation {
                                        to: 1.35
                                        duration: MatusMotion.durationMedium2
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: MatusMotion.curveStandard
                                    }

                                    NumberAnimation {
                                        to: 1
                                        duration: MatusMotion.durationMedium2
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: MatusMotion.curveStandard
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // World clock card
    Rectangle {
        id: worldClockCard

        Layout.preferredWidth: root.columnWidth
        Layout.preferredHeight: cardContent.implicitHeight + Theming.panelPadding * 2
        Layout.fillHeight: true
        radius: Theming.radiusLg
        color: Theming.withAlpha(Theming.surfaceContainerLow, MatusConfig.appearance.layerTransparency)

        ColumnLayout {
            id: cardContent

            anchors.fill: parent
            anchors.margins: Theming.panelPadding
            spacing: Theming.spacingSm

            // Header: Title + cookie edit button (opens WorldClockModal)
            RowLayout {
                id: clockHeader

                Layout.fillWidth: true
                spacing: Theming.spacingSm

                transform: Translate {
                    id: headerSlide
                }

                RevealAnim {
                    target: clockHeader
                    trigger: root.isOpen
                    slide: headerSlide
                    offset: -Math.round(24 * Theming.paddingMultiplier)
                    delayBase: 190
                }

                MatusText {
                    text: "World Clock"
                    size: Theming.fontSizeLarge
                    weight: MatusText.Weight.DemiBold
                }

                Item {
                    Layout.fillWidth: true
                }

                MatusIconButton {
                    iconName: "edit"
                    restShape: MaterialShape.Shape.Cookie9Sided
                    buttonSize: Math.round(28 * Theming.paddingMultiplier)
                    iconSize: Theming.iconSizeSm
                    bgColor: Theming.primaryContainer
                    iconColor: Theming.primaryContainerOn
                    onClicked: worldClockEditor.open()
                }
            }

            Item {
                Layout.fillHeight: true
            }

            // City rows with dividers
            Repeater {
                model: root.worldCities

                delegate: ColumnLayout {
                    id: cityCol

                    required property int index
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: Theming.spacingSm

                    transform: Translate {
                        id: citySlide
                    }

                    RevealAnim {
                        target: cityCol
                        trigger: root.isOpen
                        slide: citySlide
                        offset: -Math.round(24 * Theming.paddingMultiplier)
                        delayBase: 230 + cityCol.index * 45
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        MatusText {
                            text: cityCol.modelData.name
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.Medium
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        MatusText {
                            text: MatusWorldClockService.cityTimeString(cityCol.modelData.timeZone)
                            size: Theming.fontSizeSmall
                            weight: MatusText.Weight.DemiBold
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        visible: cityCol.index < root.worldCities.length - 1
                        color: Theming.withAlpha(Theming.outlineVariant, 0.15)
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            }
        }

        // World clock editor modal
        WorldClockModal {
            id: worldClockEditor

            visible: false
            bar: root.bar
        }
    }
}

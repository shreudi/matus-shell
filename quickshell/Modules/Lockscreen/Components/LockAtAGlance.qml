pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Services
import qs.Components.Visual

RowLayout {
    id: root

    property var player: null

    readonly property bool _hasPlayer: root.player !== null && !MatusMprisService.isIdle(root.player)
    readonly property string _title: root._hasPlayer ? (root.player.trackTitle || "") : ""
    readonly property string _artist: root._hasPlayer ? (root.player.trackArtist || root.player.identity || "") : ""
    readonly property string _artUrl: root._hasPlayer ? (root.player.trackArtUrl || "") : ""
    readonly property real _textWidth: Math.round(280 * Theming.paddingMultiplier)
    readonly property date _now: clock.date
    readonly property string _timePeriod: {
        const h = root._now.getHours()
        if (h >= 5 && h < 12)
            return "morning"
        if (h >= 12 && h < 17)
            return "afternoon"
        if (h >= 17 && h < 21)
            return "evening"
        if (h >= 21)
            return "night"
        return "midnight"
    }

    property var _quotesData: null
    property string _greeting: "Welcome back"
    property string _quote: "Take a deep breath and start your session."

    function _updateGlance(): void {
        root._pickGreeting()
        root._pickQuote()
    }

    function _pickGreeting(): void {
        const greetings = root._quotesData && root._quotesData.greetings ? root._quotesData.greetings[root._timePeriod] : null
        if (greetings && greetings.length > 0) {
            root._greeting = greetings[Math.floor(Math.random() * greetings.length)]
            return
        }
        const defaults = {
            "morning": "Good morning",
            "afternoon": "Good afternoon",
            "evening": "Good evening",
            "night": "Good night",
            "midnight": "Solemn midnight"
        }
        root._greeting = defaults[root._timePeriod] || "Hello there"
    }

    function _pickQuote(): void {
        if (!root._quotesData)
            return
        const list = root._quotesData[root._timePeriod] || root._quotesData.general || []
        if (list.length === 0)
            return
        root._quote = list[Math.floor(Math.random() * list.length)]
    }

    spacing: root._hasPlayer ? Math.round(14 * Theming.spacingMultiplier) : 0
    implicitWidth: (root._hasPlayer ? (thumbWrapper.width + spacing) : 0) + root._textWidth

    Component.onCompleted: root._updateGlance()

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
        onDateChanged: root._updateGlance()
    }

    FileView {
        id: quotesFile

        path: Quickshell.shellPath("assets/quotes.json")
        printErrors: false
        onLoaded: {
            try {
                root._quotesData = JSON.parse(text())
                root._updateGlance()
            } catch (e) {
                MatusLogger.error("Lock", "Failed to parse quotes.json: " + e)
            }
        }
    }

    // Album artwork (media mode only)
    Item {
        id: thumbWrapper

        Layout.preferredWidth: root._hasPlayer ? Math.round(86 * Theming.paddingMultiplier) : 0
        Layout.preferredHeight: Math.round(86 * Theming.paddingMultiplier)
        Layout.alignment: Qt.AlignVCenter
        visible: root._hasPlayer

        MatusMaskedImage {
            anchors.fill: parent
            radius: width / 2
            color: Theming.withAlpha(Theming.surface, 0.3)
            source: root._artUrl
            sourceSize: Qt.size(104, 104)
            cache: false
            fallbackIcon: "music_note"
            fallbackIconColor: Theming.surfaceOn
            fallbackIconSize: Math.round(width * 0.45)
        }
    }

    // Greeting/quote or track metadata column
    ColumnLayout {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: root._textWidth
        Layout.maximumWidth: root._textWidth
        spacing: Math.round(2 * Theming.spacingMultiplier)

        MatusText {
            Layout.fillWidth: true
            Layout.maximumWidth: root._textWidth
            text: root._hasPlayer ? "Now Playing" : (root._greeting + ".")
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            size: Math.round(24 * Theming.fontMultiplier)
            axes: ({
                    "wght": 600,
                    "wdth": 100,
                    "ROND": 100
                })
            elide: Text.ElideRight
        }

        MatusText {
            Layout.fillWidth: true
            Layout.maximumWidth: root._textWidth
            text: root._hasPlayer ? (root._title !== "" ? root._title : "Unknown Track") : root._quote
            color: Theming.surfaceOn
            size: root._hasPlayer ? Math.round(22 * Theming.fontMultiplier) : Math.round(16 * Theming.fontMultiplier)
            axes: ({
                    "wght": root._hasPlayer ? 600 : 500,
                    "wdth": 100,
                    "ROND": 100
                })
            wrapMode: Text.WordWrap
            elide: root._hasPlayer ? Text.ElideRight : Text.ElideNone
            maximumLineCount: root._hasPlayer ? 2 : 5
        }

        MatusText {
            Layout.fillWidth: true
            Layout.maximumWidth: root._textWidth
            visible: root._hasPlayer && root._artist !== ""
            text: root._artist
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            size: Math.round(16 * Theming.fontMultiplier)
            axes: ({
                    "wght": 500,
                    "wdth": 100,
                    "ROND": 100
                })
            elide: Text.ElideRight
        }
    }

    // Re-roll quote on tap when idle
    TapHandler {
        enabled: !root._hasPlayer
        cursorShape: Qt.PointingHandCursor
        onTapped: root._pickQuote()
    }
}

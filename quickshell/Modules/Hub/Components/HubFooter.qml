pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Components.Animations
import qs.Components.Visual

// Pinned contextual quote footer for the Hub home view
Item {
    id: root

    property var _quotesData: null
    property string _currentQuote: "Stay curious. There's always more to learn."
    property bool _quoteFading: false
    property string _pendingQuote: ""

    function pickRandomQuote(): void {
        if (!root._quotesData)
            return
        const hour = MatusTime.hours
        let period = "general"
        if (hour >= 5 && hour < 12)
            period = "morning"
        else if (hour >= 12 && hour < 17)
            period = "afternoon"
        else if (hour >= 17 && hour < 21)
            period = "evening"
        else if (hour >= 21)
            period = "night"
        else
            period = "midnight"

        const periodList = root._quotesData[period] || []
        const generalList = root._quotesData.general || []
        const pool = periodList.concat(generalList)

        if (pool.length === 0)
            return
        let nextQuote = pool[Math.floor(Math.random() * pool.length)]
        if (pool.length > 1 && nextQuote === root._currentQuote) {
            nextQuote = pool[(pool.indexOf(nextQuote) + 1) % pool.length]
        }

        root._pendingQuote = nextQuote
        root._quoteFading = true
        fadeTimer.restart()
    }

    implicitHeight: Math.round(24 * Theming.paddingMultiplier)

    Component.onCompleted: {
        if (quotesFile.loaded) {
            try {
                root._quotesData = JSON.parse(quotesFile.text())
                root.pickRandomQuote()
            } catch (e) {
                // FileView loads asynchronously
            }
        }
    }

    Timer {
        id: fadeTimer

        interval: MatusMotion.durationShort2
        onTriggered: {
            root._currentQuote = root._pendingQuote
            root._quoteFading = false
        }
    }

    FileView {
        id: quotesFile

        path: Quickshell.shellPath("assets/quotes.json")
        printErrors: false
        onLoaded: {
            try {
                root._quotesData = JSON.parse(text())
                root.pickRandomQuote()
            } catch (e) {
                MatusLogger.error("Hub", "Failed to parse quotes.json: " + e)
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: Math.round(8 * Theming.spacingMultiplier)

        MatusIcon {
            text: "format_quote"
            font.pixelSize: Math.round(18 * Theming.fontMultiplier)
            color: Theming.surfaceOn
            opacity: 0.85
        }

        MatusText {
            Layout.fillWidth: true
            text: root._currentQuote
            size: Math.round(13 * Theming.fontMultiplier)
            color: Theming.surfaceVariantOn
            opacity: root._quoteFading ? 0.0 : (quoteArea.containsMouse ? 1.0 : 0.85)
            elide: Text.ElideRight
            maximumLineCount: 1

            Behavior on opacity {
                MatusAnim {
                    type: MatusAnim.FastEffects
                }
            }
        }
    }

    MouseArea {
        id: quoteArea

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: root.pickRandomQuote()
    }
}

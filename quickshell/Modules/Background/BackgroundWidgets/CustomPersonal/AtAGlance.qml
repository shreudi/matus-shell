pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Visual

// At-a-glance greeting, date, and rotating status line widget (unscaled bases)
Item {
    id: root

    property string greetingColorRole: root.cfg.greetingColor
    property string dateColorRole: root.cfg.dateColor
    property string contentColorRole: root.cfg.contentColor

    readonly property var cfg: MatusConfig.backgroundWidgets.atAGlance

    // Minute-aligned clock; the 10-minute block re-rolls greeting + quote
    readonly property date now: clock.date
    readonly property int tenMinuteBlock: Math.floor(root.now.getMinutes() / 10)
    readonly property string timePeriod: {
        const h = root.now.getHours()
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
    readonly property string dateString: root.now.toLocaleDateString(Qt.locale(), "dddd, MMMM d")

    // Quotes content (quotes.json) + swap-fade state for the quote line
    property var quotesData: null
    property string greeting: ""
    property string displayedQuote: ""
    property string pendingQuote: ""
    property real quoteTextOpacity: 1.0

    // Bluetooth battery line + swap-fade state; binding re-evaluates on
    // device model dataChanged (connect/disconnect/battery) and adapter swap
    // Media mode (Pixel Now Playing): while a player is active the greeting
    // becomes "Now Playing", the date line becomes the title and the content
    // line becomes "By artist"; reverting as soon as playback stops
    readonly property bool mediaActive: MatusMprisService.activePlayer && MatusMprisService.activePlayer.isPlaying
    readonly property bool mediaMode: root.cfg.showMedia && root.mediaActive
    readonly property string mediaTitle: root.mediaActive ? (MatusMprisService.activePlayer.trackTitle || "Unknown Track") : ""
    readonly property string mediaArtist: root.mediaActive ? (MatusMprisService.activePlayer.trackArtist || "Unknown Artist") : ""

    // Content line priority (Pixel At a Glance): weather is the ambient
    // default while ready, Bluetooth battery steps in only when weather is
    // toggled off or unavailable, quote is idle fill
    readonly property bool weatherReady: !MatusWeatherService.loading && MatusWeatherService.temperature !== "--" && MatusWeatherService.condition !== ""
    readonly property string weatherText: MatusWeatherService.temperature + " " + MatusWeatherService.condition
    readonly property var batteryDevices: {
        const devices = MatusBluetoothService.devices
        const values = devices ? devices.values : []
        return values.filter(d => d && d.connected && d.batteryAvailable)
    }
    property string displayedBluetooth: ""
    property string pendingBluetooth: ""
    property real bluetoothTextOpacity: 1.0

    // Colors (matugen roles picked by config key)
    readonly property color greetingColor: Theming.roleColor(root.greetingColorRole)
    readonly property color dateColor: Theming.roleColor(root.dateColorRole)
    readonly property color contentColor: Theming.roleColor(root.contentColorRole)

    // Fixed width keeps the widget's anchor and alignment rock-solid across
    // greeting, date, weather, quote and Now Playing track-title changes
    readonly property real _fixedWidth: Math.max(200, root.cfg.maxWidth || 440)

    function pickGreeting() {
        const greetings = root.quotesData && root.quotesData.greetings ? root.quotesData.greetings[root.timePeriod] : null
        if (greetings && greetings.length > 0) {
            root.greeting = greetings[Math.floor(Math.random() * greetings.length)]
            return
        }
        // Fallbacks while quotes.json is loading or the key is missing
        const defaults = {
            "morning": "Good morning",
            "afternoon": "Good afternoon",
            "evening": "Good evening",
            "night": "Good night",
            "midnight": "Solemn midnight"
        }
        root.greeting = defaults[root.timePeriod]
    }

    function pickQuote() {
        if (!root.quotesData)
            return
        let list = root.quotesData[root.timePeriod] || root.quotesData.general || []
        if (list.length === 0)
            return
        const quote = list[Math.floor(Math.random() * list.length)]
        // Fade the swap only when the quote line is currently showing
        if (root.displayedQuote !== "" && quote !== root.displayedQuote) {
            root.pendingQuote = quote
            root.quoteTextOpacity = 0.0
            quoteFadeTimer.restart()
        } else {
            root.displayedQuote = quote
            root.quoteTextOpacity = 1.0
        }
    }

    function updateBluetoothText() {
        let text = ""
        if (root.batteryDevices.length === 1) {
            text = root.batteryDevices[0].name + " · " + Math.round(root.batteryDevices[0].battery * 100) + "%"
        } else if (root.batteryDevices.length > 1) {
            const parts = []
            for (let i = 0; i < root.batteryDevices.length; i++)
                parts.push(Math.round(root.batteryDevices[i].battery * 100) + "%")
            text = root.batteryDevices.length + " devices · " + parts.join(", ")
        }

        if (root.displayedBluetooth !== "" && text !== "" && text !== root.displayedBluetooth) {
            root.pendingBluetooth = text
            root.bluetoothTextOpacity = 0.0
            bluetoothFadeTimer.restart()
        } else {
            // Disarm an in-flight fade on disconnect — an armed timer would
            // replay stale battery text for a device that just went away
            if (text === "") {
                root.pendingBluetooth = ""
                bluetoothFadeTimer.stop()
            }
            root.displayedBluetooth = text
            root.bluetoothTextOpacity = text !== "" ? 1.0 : 0.0
        }
    }

    function textAlignment() {
        if (root.cfg.alignment === "center")
            return Text.AlignHCenter
        if (root.cfg.alignment === "right")
            return Text.AlignRight
        return Text.AlignLeft
    }

    implicitWidth: root._fixedWidth
    implicitHeight: content.implicitHeight > 0 ? content.implicitHeight : 120
    // Self-size the root — the wrapper reads implicit* only and nothing else
    // pushes size down, so an unsized root leaves the resize-handle anchors
    // and hover on a 0x0 rect (AnalogClock pattern)
    width: implicitWidth
    height: implicitHeight

    // Pre-entrance state — PopAnim.start() animates to final values (AnalogClock pattern)
    opacity: 0.0
    scale: 0.9

    Component.onCompleted: {
        root.pickGreeting()
        root.pickQuote()
        root.updateBluetoothText()
        Qt.callLater(popAnim.start)
    }

    onTenMinuteBlockChanged: {
        root.pickGreeting()
        root.pickQuote()
        root.updateBluetoothText()
    }
    onTimePeriodChanged: {
        root.pickGreeting()
        root.pickQuote()
    }
    onQuotesDataChanged: {
        root.pickGreeting()
        root.pickQuote()
    }
    onBatteryDevicesChanged: root.updateBluetoothText()

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Bundled greeting/quote content — read via shellPath from the shared bundled assets dir
    FileView {
        id: quotesFile

        path: Quickshell.shellPath("assets/quotes.json")
        printErrors: false
        onLoaded: {
            try {
                root.quotesData = JSON.parse(text())
            } catch (e) {
                MatusLogger.error("AAG", "Failed to parse quotes.json: " + e)
            }
        }
    }

    PopAnim {
        id: popAnim

        target: root
    }

    // Text swap-fades (nandoroid pattern: pending text + opacity + short timer)
    Timer {
        id: quoteFadeTimer

        interval: MatusMotion.durationShort4
        onTriggered: {
            root.displayedQuote = root.pendingQuote
            root.quoteTextOpacity = 1.0
        }
    }

    Timer {
        id: bluetoothFadeTimer

        interval: MatusMotion.durationShort4
        onTriggered: {
            root.displayedBluetooth = root.pendingBluetooth
            root.bluetoothTextOpacity = 1.0
        }
    }

    // Text stack
    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 8

        // Greeting line
        MatusText {
            visible: root.cfg.showGreeting
            text: root.mediaMode ? "Now Playing" : root.greeting + "."
            color: root.greetingColor
            size: root.cfg.fontSize * 1.2
            weight: MatusText.Weight.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.fillWidth: true
            horizontalAlignment: root.textAlignment()
        }

        // Date line
        MatusText {
            visible: root.cfg.showDate
            text: root.mediaMode ? root.mediaTitle : "It's " + root.dateString
            color: root.dateColor
            size: root.cfg.fontSize
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.fillWidth: true
            horizontalAlignment: root.textAlignment()
        }

        // Rotating content: Now Playing artist, weather, Bluetooth battery or
        // quote (stacked at the same spot with a constant single-line height)
        Item {
            id: contentStack

            readonly property bool mediaVisible: root.mediaMode
            readonly property bool weatherVisible: !contentStack.mediaVisible && root.cfg.showWeather && root.weatherReady
            readonly property bool bluetoothVisible: root.cfg.showQuote && !contentStack.mediaVisible && !contentStack.weatherVisible && root.displayedBluetooth !== ""
            readonly property bool quoteVisible: root.cfg.showQuote && !contentStack.mediaVisible && !contentStack.weatherVisible && root.displayedBluetooth === "" && root.displayedQuote !== ""
            readonly property bool anyEnabled: root.cfg.showMedia || root.cfg.showWeather || root.cfg.showQuote

            visible: contentStack.anyEnabled
            Layout.fillWidth: true
            implicitHeight: Math.max(mediaLine.implicitHeight, weatherLine.implicitHeight, btLine.implicitHeight, quoteLine.implicitHeight, Math.ceil(root.cfg.fontSize * 0.8 * 1.35))

            MatusText {
                id: mediaLine

                width: parent.width
                text: root.mediaMode ? "By " + root.mediaArtist : ""
                opacity: parent.mediaVisible ? 1.0 : 0.0
                visible: opacity > 0.0
                color: root.contentColor
                size: root.cfg.fontSize * 0.8
                elide: Text.ElideRight
                maximumLineCount: 1
                horizontalAlignment: root.textAlignment()

                Behavior on opacity {
                    NumberAnimation {
                        duration: MatusMotion.durationShort4
                        easing.bezierCurve: MatusMotion.curveDefaultEffects
                    }
                }
            }

            MatusText {
                id: weatherLine

                width: parent.width
                text: root.weatherText
                opacity: parent.weatherVisible ? 1.0 : 0.0
                visible: opacity > 0.0
                color: root.contentColor
                size: root.cfg.fontSize * 0.8
                elide: Text.ElideRight
                maximumLineCount: 1
                horizontalAlignment: root.textAlignment()

                Behavior on opacity {
                    NumberAnimation {
                        duration: MatusMotion.durationShort4
                        easing.bezierCurve: MatusMotion.curveDefaultEffects
                    }
                }
            }

            MatusText {
                id: btLine

                width: parent.width
                text: root.displayedBluetooth
                opacity: parent.bluetoothVisible ? root.bluetoothTextOpacity : 0.0
                visible: opacity > 0.0
                color: root.contentColor
                size: root.cfg.fontSize * 0.8
                elide: Text.ElideRight
                maximumLineCount: 1
                horizontalAlignment: root.textAlignment()

                Behavior on opacity {
                    NumberAnimation {
                        duration: MatusMotion.durationShort4
                        easing.bezierCurve: MatusMotion.curveDefaultEffects
                    }
                }
            }

            MatusText {
                id: quoteLine

                width: parent.width
                text: root.displayedQuote
                opacity: parent.quoteVisible ? root.quoteTextOpacity : 0.0
                visible: opacity > 0.0
                color: root.contentColor
                size: root.cfg.fontSize * 0.8
                elide: Text.ElideRight
                maximumLineCount: 1
                horizontalAlignment: root.textAlignment()

                Behavior on opacity {
                    NumberAnimation {
                        duration: MatusMotion.durationShort4
                        easing.bezierCurve: MatusMotion.curveDefaultEffects
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Components.Animations
import qs.Components.Visual
import qs.Modules.Drawers.Launcher.Components

// Calculator command view using qalc.
Item {
    id: root

    property string filterText: ""

    property string _expression: ""
    property string _resultText: ""
    property string _rawResult: ""
    property string _errorText: ""
    property bool _hasError: false
    property bool _busy: false
    property string _requestedExpression: ""
    property bool _queued: false
    property string _stdoutText: ""
    property string _stderrText: ""

    signal closeRequested

    function activateCurrent() {
        if (_busy || _hasError || _rawResult.length === 0)
            return
        Quickshell.clipboardText = _rawResult
        MatusLogger.log("Calc", "Copied result: " + _rawResult)
        closeRequested()
    }

    function refresh() {
    }

    function dismiss() {
        debounceTimer.stop()
    }

    function _firstLine(text) {
        const lines = text.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (line.length > 0)
                return line
        }
        return ""
    }

    function _queueEvaluation(expr) {
        if (expr.length === 0)
            return
        if (evalProc.running) {
            _queued = true
            return
        }
        _startEvaluation(expr)
    }

    function _startEvaluation(expr) {
        _requestedExpression = expr
        _stdoutText = ""
        _stderrText = ""
        _busy = true
        evalProc.command = ["qalc", "-t", "--", expr]
        evalProc.running = true
    }

    function _resetState() {
        _resultText = ""
        _rawResult = ""
        _errorText = ""
        _hasError = false
        _busy = false
        _queued = false
    }

    onFilterTextChanged: {
        const expr = filterText.trim()
        _expression = expr
        _resultText = ""
        _rawResult = ""
        _errorText = ""
        _hasError = false

        if (expr.length === 0) {
            debounceTimer.stop()
            _resetState()
            return
        }

        debounceTimer.restart()
    }

    implicitHeight: resultCard.implicitHeight

    Timer {
        id: debounceTimer

        interval: MatusMotion.durationMedium2
        repeat: false
        onTriggered: root._queueEvaluation(root._expression)
    }

    Process {
        id: evalProc

        running: false

        stdout: StdioCollector {
            onStreamFinished: root._stdoutText = text
        }

        stderr: StdioCollector {
            onStreamFinished: root._stderrText = text
        }

        onExited: function (exitCode) {
            const stdoutText = root._stdoutText
            const stderrText = root._stderrText.trim()
            const raw = root._firstLine(stdoutText)

            root._busy = false

            if (root._requestedExpression !== root._expression) {
                if (root._queued) {
                    root._queued = false
                    root._queueEvaluation(root._expression)
                }
                return
            }

            if (exitCode !== 0 || raw.length === 0) {
                root._hasError = true
                root._errorText = stderrText.length > 0 ? stderrText : "Invalid expression"
                root._resultText = ""
                root._rawResult = ""
                if (stderrText.length > 0)
                    MatusLogger.warn("Calc", "qalc error: " + stderrText)
                else
                    MatusLogger.warn("Calc", "qalc exited with code " + exitCode)
            } else {
                root._rawResult = raw
                root._resultText = root._requestedExpression + " = " + raw
                root._hasError = false
                root._errorText = ""
                if (stderrText.length > 0)
                    MatusLogger.warn("Calc", "qalc warning: " + stderrText)
            }

            if (root._queued) {
                root._queued = false
                root._queueEvaluation(root._expression)
            }
        }
    }

    // Result card
    Item {
        id: resultCard

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        implicitHeight: Math.max(Theming.launcherRowHeight, resultRow.implicitHeight + Theming.spacingMd * 2)

        LauncherRowBackground {
            id: resultBg

            selected: true
            hovered: resultMouse.containsMouse
            pressed: resultMouse.pressed
            groupFirst: true
            groupLast: true
        }

        RowLayout {
            id: resultRow

            anchors.fill: parent
            anchors.margins: Theming.spacingMd
            spacing: Theming.spacingMd

            MatusIcon {
                text: "function"
                color: resultBg.iconColor
                font.pixelSize: Theming.iconSizeLg
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                MatusText {
                    text: {
                        if (root._expression.length === 0)
                            return "Type a math expression..."
                        if (root._busy)
                            return "Calculating..."
                        if (root._hasError)
                            return root._errorText
                        if (root._resultText.length > 0)
                            return root._resultText
                        return "Calculating..."
                    }
                    color: resultBg.accentSelected ? Theming.primaryOn : (root._hasError ? Theming.error : Theming.surfaceOn)
                    size: Theming.fontSizeNormal
                    weight: MatusText.Weight.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                MatusText {
                    text: "Press Enter to copy"
                    visible: !root._busy && !root._hasError && root._rawResult.length > 0
                    color: resultBg.secondaryTextColor
                    size: Theming.fontSizeSmallie
                    Layout.fillWidth: true
                }
            }
        }

        MouseArea {
            id: resultMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root._rawResult.length > 0 && !root._busy && !root._hasError ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.activateCurrent()
        }
    }
}

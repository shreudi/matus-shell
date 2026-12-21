pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core

// Centralized yad file/folder picker frontend; forces CWD to $HOME.
Item {
    id: root

    readonly property bool picking: proc.running

    readonly property string _home: Quickshell.env("HOME") || ("/home/" + (Quickshell.env("USER") || "user"))
    readonly property int _defaultWidth: 840
    readonly property int _defaultHeight: 560
    property var _callback: null

    // Single-flight by design: a second pick() overwrites the pending callback.
    function pick(options, callbackFn) {
        root._callback = callbackFn || null

        var args = ["yad", "--file", "--center", "--on-top"]
        args.push("--title=" + (options.title || "Select"))
        args.push("--filename=" + (options.startDir || root._home) + "/")
        args.push("--width=" + (options.width !== undefined ? options.width : root._defaultWidth))
        args.push("--height=" + (options.height !== undefined ? options.height : root._defaultHeight))
        args.push("--button=Select:0", "--button=Cancel:1")
        if (options.fileFilter !== undefined)
            args.push("--file-filter=" + options.fileFilter)
        if (options.directory === true)
            args.push("--directory")
        if (options.preview === true)
            args.push("--add-preview", "--large-preview")

        MatusLogger.log("Yad", "Opening picker: " + options.title)
        proc.exec(args)
    }

    Process {
        id: proc

        workingDirectory: root._home
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                if (path.length > 0 && root._callback)
                    root._callback(path)
            }
        }
        onExited: function (exitCode) {
            if (exitCode !== 0)
                MatusLogger.log("Yad", "Picker cancelled (exit " + exitCode + ")")
            root._callback = null
        }
    }
}

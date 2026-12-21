pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Services

// User profile picture state and picker backed by ~/.face.
Item {
    id: root

    // Empty when _faceFile is briefly cleared so bound Images reload ~/.face.
    readonly property url faceUrl: _faceFile !== "" ? ("file://" + _home + "/" + _faceFile) : ""

    readonly property string _home: Quickshell.env("HOME") || ("/home/" + (Quickshell.env("USER") || "user"))
    property string _faceFile: ".face"

    function pickImage() {
        MatusYadService.pick({
            "title": "Pick profile picture",
            "preview": true
        }, function (path) {
            root._applyPick(path)
        })
    }

    function _applyPick(pickedPath) {
        if (pickedPath.length === 0)
            return
        MatusLogger.log("Pro", "Applying pick: " + pickedPath)
        cpProc.exec(["cp", pickedPath, _home + "/.face"])
    }

    // Cycle _faceFile through "" on success so bound Images re-read the new bytes.
    Process {
        id: cpProc

        onExited: function (exitCode) {
            if (exitCode === 0) {
                _faceFile = ""
                Qt.callLater(() => {
                    _faceFile = ".face"
                })
                MatusLogger.log("Pro", "Profile picture updated")
            } else {
                MatusLogger.error("Pro", "cp failed (exit " + exitCode + ")")
            }
        }
    }

    // One-shot fallback to ~/.face.icon when ~/.face is absent.
    FileView {
        id: faceFallbackProbe

        path: root._home + "/.face"
        printErrors: false
        onLoadFailed: {
            root._faceFile = ".face.icon"
            MatusLogger.log("Pro", "No ~/.face, falling back to ~/.face.icon")
        }
        onLoaded: MatusLogger.log("Pro", "Using ~/.face")
    }
}

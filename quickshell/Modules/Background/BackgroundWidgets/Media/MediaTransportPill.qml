pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core

// Shared transport pill: bare previous/next skips flanked around a centered overlapping cookie play/pause button
Rectangle {
    id: root

    property var player: null
    property bool preview: false
    property bool previewPlaying: false
    property bool usePrimaryContainer: false
    property real scaleFactor: 1.0
    property real pillWidth: 118
    property real pillHeight: 34
    property real sideMargin: 8
    property real seekSize: 30
    property real seekIconSize: 16
    property real cookieSize: 44
    property real cookieIconSize: 21

    implicitWidth: root.pillWidth * root.scaleFactor
    implicitHeight: root.pillHeight * root.scaleFactor
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: root.usePrimaryContainer ? Theming.primaryContainer : Theming.tertiaryContainer

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.sideMargin * root.scaleFactor
        anchors.rightMargin: root.sideMargin * root.scaleFactor
        spacing: 6 * root.scaleFactor

        MediaSeekButton {
            usePrimaryContainer: root.usePrimaryContainer
            player: root.player
            preview: root.preview
            direction: "previous"
            cookie: false
            bare: true
            buttonSize: root.seekSize * root.scaleFactor
            iconSize: root.seekIconSize * root.scaleFactor
        }

        Item {
            Layout.fillWidth: true
        }

        MediaSeekButton {
            usePrimaryContainer: root.usePrimaryContainer
            player: root.player
            preview: root.preview
            direction: "next"
            cookie: false
            bare: true
            buttonSize: root.seekSize * root.scaleFactor
            iconSize: root.seekIconSize * root.scaleFactor
        }
    }

    MediaPlaybackCircleButton {
        anchors.centerIn: parent
        player: root.player
        preview: root.preview
        previewPlaying: root.previewPlaying
        buttonSize: root.cookieSize * root.scaleFactor
        iconSize: root.cookieIconSize * root.scaleFactor
        z: 2
    }
}

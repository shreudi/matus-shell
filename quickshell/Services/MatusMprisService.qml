pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs.Core

Item {
    id: root

    readonly property list<MprisPlayer> availablePlayers: Mpris.players.values
    property MprisPlayer activePlayer: null
    property real activePlayerStableLength: 0

    function isIdle(player) {
        return player && player.playbackState === MprisPlaybackState.Stopped && !player.trackTitle && !player.trackArtist
    }

    function _resolveActivePlayer() {
        const playing = availablePlayers.find(p => p.isPlaying)
        if (playing) {
            activePlayer = playing
            _persistIdentity(playing.identity)
            return
        }
        if (activePlayer && availablePlayers.indexOf(activePlayer) >= 0 && !isIdle(activePlayer))
            return
        const savedId = MatusState.lastPlayerIdentity
        if (savedId) {
            const match = availablePlayers.find(p => p.identity === savedId)
            if (match && !isIdle(match)) {
                activePlayer = match
                return
            }
        }
        activePlayer = availablePlayers.find(p => p.canControl && !isIdle(p)) ?? null
        if (activePlayer)
            _persistIdentity(activePlayer.identity)
    }

    function setActivePlayer(player) {
        activePlayer = player
        if (player)
            _persistIdentity(player.identity)
    }

    function _persistIdentity(identity) {
        if (identity && MatusState.lastPlayerIdentity !== identity) {
            MatusState.lastPlayerIdentity = identity
            MatusLogger.log("MP", "Active player: " + identity)
        }
    }

    function previousOrRewind() {
        if (!activePlayer)
            return
        if (activePlayer.position > 8 && activePlayer.canSeek)
            activePlayer.position = 0.1
        else if (activePlayer.canGoPrevious)
            activePlayer.previous()
    }

    function lengthStr(seconds) {
        if (seconds < 0 || !isFinite(seconds))
            return "-:--"

        var hours = Math.floor(seconds / 3600)
        var mins = Math.floor((seconds % 3600) / 60)
        var secs = Math.floor(seconds % 60).toString().padStart(2, "0")
        if (hours > 0)
            return hours + ":" + mins.toString().padStart(2, "0") + ":" + secs

        return mins + ":" + secs
    }

    onActivePlayerChanged: {
        activePlayerStableLength = (activePlayer && activePlayer.lengthSupported && activePlayer.length > 1) ? activePlayer.length : 0
    }

    onAvailablePlayersChanged: _resolveActivePlayer()

    Component.onCompleted: _resolveActivePlayer()

    Connections {
        function onTrackTitleChanged() {
            root.activePlayerStableLength = (root.activePlayer && root.activePlayer.lengthSupported && root.activePlayer.length > 1) ? root.activePlayer.length : 0
            if (root.isIdle(root.activePlayer))
                root._resolveActivePlayer()
        }

        function onTrackArtistChanged() {
            if (root.isIdle(root.activePlayer))
                root._resolveActivePlayer()
        }

        function onLengthChanged() {
            if (root.activePlayer && root.activePlayer.lengthSupported && root.activePlayer.length > 1)
                root.activePlayerStableLength = root.activePlayer.length
        }

        function onPlaybackStateChanged() {
            if (root.isIdle(root.activePlayer))
                root._resolveActivePlayer()
        }

        target: root.activePlayer
    }

    Instantiator {
        model: root.availablePlayers

        delegate: Connections {
            required property MprisPlayer modelData

            function onIsPlayingChanged() {
                if (modelData.isPlaying)
                    root._resolveActivePlayer()
            }

            target: modelData
        }
    }

    Timer {
        interval: 1500
        running: root.activePlayer ? (root.activePlayer.playbackState === MprisPlaybackState.Playing && root.activePlayer.positionSupported) : false
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.activePlayer) {
                if (root.availablePlayers.indexOf(root.activePlayer) === -1) {
                    root._resolveActivePlayer()
                    return
                }
                root.activePlayer.positionChanged()
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Services

// Start Services on boot
QtObject {
    readonly property var daemon: MatusDaemonService
    readonly property var matugen: MatusMatugenService
    readonly property var network: MatusNetworkService
    readonly property var bluetooth: MatusBluetoothService
    readonly property var mpris: MatusMprisService
    readonly property var battery: MatusBatteryService
    readonly property var powerProfile: MatusPowerProfileService
    readonly property var idle: MatusIdleService
    readonly property var nightLight: MatusNightLightService
    readonly property var display: MatusDisplayService
    readonly property var face: MatusFaceService
    readonly property var system: MatusSystemService
    readonly property var gpu: MatusGpuService
    readonly property var wallpaper: MatusWallpaperService
    readonly property var weather: MatusWeatherService
    readonly property var lyrics: MatusLyricsService
    readonly property var pomodoro: MatusPomodoroService
    readonly property var stopwatch: MatusStopwatchService
    readonly property var timer: MatusTimerService
    readonly property var alarm: MatusAlarmService
    readonly property var session: MatusSessionService
    readonly property var lock: MatusLockService
    readonly property var notification: MatusNotificationService
    readonly property var taskbar: MatusTaskbarService
    readonly property var sound: MatusSoundService
    readonly property var hyprLayerRules: HyprLayerRulesService
}

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

echo "Testing Matushell global shortcuts via hyprctl"
echo ""

dispatch() {
    local name="$1"
    echo ">>> Dispatching: $name"
    hyprctl dispatch "hl.dsp.global('matushell:$name')" 2>/dev/null || echo "    (hyprctl dispatch attempted)"
}

echo "=== Shell shortcuts ==="
echo ""
echo "--- Sidebar toggle ---"
dispatch "sidebar"
sleep 1.5
dispatch "sidebar"
sleep 0.5

echo ""
echo "--- Control center toggle ---"
dispatch "controlCenter"
sleep 1.5
dispatch "controlCenter"
sleep 0.5

echo ""
echo "--- Notification view toggle ---"
dispatch "notificationView"
sleep 1.5
dispatch "notificationView"
sleep 0.5

echo ""
echo "--- Theme toggle ---"
dispatch "themeToggle"
sleep 1
dispatch "themeToggle"
sleep 0.5

echo ""
echo "--- Game Mode toggle ---"
dispatch "toggleGamemode"
sleep 1
dispatch "toggleGamemode"
sleep 0.5

echo ""
echo "--- Launcher toggle ---"
dispatch "launcher"
sleep 1.5
dispatch "launcher"
sleep 0.5

echo ""
echo "--- Launcher interrupt ---"
dispatch "launcherInterrupt"
sleep 0.5

echo ""
echo "--- Emoji picker toggle ---"
dispatch "emoji"
sleep 1.5
dispatch "emoji"
sleep 0.5

echo ""
echo "--- Wallpaper carousel toggle ---"
dispatch "wallpaperCarousel"
sleep 1.5
dispatch "wallpaperCarousel"
sleep 0.5

echo ""
echo "--- Power menu toggle ---"
dispatch "powerMenu"
sleep 1.5
dispatch "powerMenu"
sleep 0.5

echo ""
echo "--- Edit mode toggle ---"
dispatch "editModeToggle"
sleep 1.5
dispatch "editModeToggle"
sleep 0.5

echo ""
echo "--- Hub toggle ---"
dispatch "hub"
sleep 1.5
dispatch "hub"
sleep 0.5

echo ""
echo "--- Wallpaper picker toggle ---"
dispatch "wallpaperPicker"
sleep 1.5
dispatch "wallpaperPicker"
sleep 0.5

echo ""
echo "--- System monitor toggle ---"
dispatch "systemMonitor"
sleep 1.5
dispatch "systemMonitor"
sleep 0.5

echo ""
echo "--- Color picker (interactive: click a pixel, or press Esc to cancel) ---"
dispatch "colorPicker"
sleep 3

echo ""
echo "--- Capture text / OCR (interactive: drag a region, or press Esc to cancel) ---"
dispatch "captureText"
sleep 3

echo ""
echo "--- Screen snipper - Region (interactive: drag a region, or press Esc to cancel) ---"
dispatch "screenshotRegion"
sleep 3

echo ""
echo "--- Screen snipper - Fullscreen (interactive: click anywhere, or press Esc to cancel) ---"
dispatch "screenshotFullscreen"
sleep 3

echo ""
echo "--- Screen snipper - Fullscreen Now (immediate capture) ---"
dispatch "screenshotFullscreenNow"
sleep 3

echo ""
echo "--- Screen recorder - Region (interactive: drag a region, or press Esc to cancel) ---"
dispatch "recordRegion"
sleep 3

echo ""
echo "--- Screen recorder - Fullscreen (interactive: click anywhere, or press Esc to cancel) ---"
dispatch "recordFullscreen"
sleep 3

echo ""
echo "--- Screen recorder - Fullscreen Now (toggle recording) ---"
dispatch "recordFullscreenNow"
sleep 3

echo ""
echo "=== OSD shortcuts ==="
echo ""
echo "--- Volume up ---"
dispatch "volumeUp"
sleep 2

echo "--- Volume down ---"
dispatch "volumeDown"
sleep 2

echo "--- Volume mute toggle ---"
dispatch "volumeMute"
sleep 2
dispatch "volumeMute"
sleep 2

echo "--- Brightness up ---"
dispatch "brightnessUp"
sleep 2

echo "--- Brightness down ---"
dispatch "brightnessDown"
sleep 2

echo ""
echo "--- Start sleep countdown (move mouse to cancel) ---"
dispatch "startSleepCountdown"
sleep 3
echo "    (move mouse or press a key to cancel countdown)"

echo ""
echo "Done. All shortcuts tested."

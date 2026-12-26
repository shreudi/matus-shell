pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Services
import qs.Modules.Hub.Components
import qs.Modules.Hub.Pages.AboutUpdates.Components

HubPageBase {
    id: root

    function _statusBadgeText(info: var): string {
        if (!MatusAboutService.checkedRemote || !info)
            return ""
        if (info.status === MatusAboutService.statusOutdated)
            return "Update available"
        if (info.status === MatusAboutService.statusUpToDate)
            return "Up to date"
        return ""
    }

    function _statusBadgeIcon(info: var): string {
        if (!MatusAboutService.checkedRemote || !info)
            return ""
        if (info.status === MatusAboutService.statusOutdated)
            return "upgrade"
        if (info.status === MatusAboutService.statusUpToDate)
            return "check_circle"
        return ""
    }

    title: "About & Updates"

    Component.onCompleted: MatusAboutService.refreshLocal()

    // Hero banner
    AboutHeroCard {
        Layout.fillWidth: true
        tone: root.tone
    }

    // Compact spacing between hero and user card
    Item {
        implicitHeight: Math.round(6 * Theming.spacingMultiplier)
    }

    // User profile card
    AboutUserCard {
        Layout.fillWidth: true
        tone: root.tone
    }

    // System specs
    HubSectionHeader {
        text: "System"
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "dns"
        label: "Hostname"
        value: MatusAboutService.hostname
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "laptop"
        label: "Device"
        value: MatusAboutService.device
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "deployed_code"
        label: "Distro"
        value: MatusAboutService.distro
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "memory_alt"
        label: "Kernel"
        value: MatusAboutService.kernel
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "developer_board"
        label: "Firmware"
        value: MatusAboutService.firmware
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "schedule"
        label: "Uptime"
        value: MatusSystemService.uptimeString
    }

    // Hardware specs
    HubSectionHeader {
        text: "Hardware"
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "memory"
        label: "CPU"
        value: MatusAboutService.cpu
    }

    AboutSpecRow {
        visible: MatusAboutService.gpus.length === 0
        tone: root.tone
        iconName: "videocam"
        label: "GPU"
        value: ""
    }

    Repeater {
        model: MatusAboutService.gpus

        AboutSpecRow {
            required property int index
            required property string modelData

            tone: root.tone
            iconName: "videocam"
            label: MatusAboutService.gpus.length > 1 ? ("GPU " + (index + 1)) : "GPU"
            value: modelData
        }
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "storage"
        label: "Memory"
        value: MatusAboutService.memoryFormatted
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "hard_drive"
        label: "Storage"
        value: MatusAboutService.storageFormatted
    }

    // Software & versions
    HubSectionHeader {
        text: "Software & Versions"
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "terminal"
        label: "matus"
        value: MatusAboutService.matusVersion
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "layers"
        label: "matus-shell"
        value: MatusAboutService.shellInfo.displayLine || MatusAboutService.shellInfo.packageVersion || MatusAboutService.shellInfo.localCommit || ""
        mono: true
        badgeText: root._statusBadgeText(MatusAboutService.shellInfo)
        badgeIcon: root._statusBadgeIcon(MatusAboutService.shellInfo)
        badgeHighlight: MatusAboutService.shellInfo.status === MatusAboutService.statusOutdated
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "folder_special"
        label: "matus-dots"
        value: MatusAboutService.dotsInfo.found ? (MatusAboutService.dotsInfo.displayLine || MatusAboutService.dotsInfo.localCommit || "") : "Not installed"
        mono: MatusAboutService.dotsInfo.found ?? false
        badgeText: MatusAboutService.dotsInfo.found ? root._statusBadgeText(MatusAboutService.dotsInfo) : ""
        badgeIcon: MatusAboutService.dotsInfo.found ? root._statusBadgeIcon(MatusAboutService.dotsInfo) : ""
        badgeHighlight: Boolean(MatusAboutService.dotsInfo.found) && MatusAboutService.dotsInfo.status === MatusAboutService.statusOutdated
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "widgets"
        label: "Quickshell"
        value: MatusAboutService.dependencyVersion("qs")
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "window"
        label: "Hyprland"
        value: MatusAboutService.dependencyVersion("hyprctl")
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "palette"
        label: "Matugen"
        value: MatusAboutService.dependencyVersion("matugen")
        mono: true
    }

    AboutSpecRow {
        tone: root.tone
        iconName: "wallpaper"
        label: "skwd-walld"
        value: MatusAboutService.dependencyVersion("skwd-walld")
        mono: true
    }

    // About & links
    HubSectionHeader {
        text: "About & Links"
    }

    AboutLinksGrid {
        Layout.fillWidth: true
        tone: root.tone
    }
}

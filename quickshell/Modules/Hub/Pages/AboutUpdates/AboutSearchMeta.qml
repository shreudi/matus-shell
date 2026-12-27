pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    // Search metadata for the System, Plugins, About chapter — colocated with the pages it describes.
    readonly property var entries: [
        {
            route: "devices/display",
            section: "SYSTEM & DEVICES",
            title: "Display & monitors",
            subtitle: "Monitors, resolution, refresh rates, and scaling",
            keywords: "display monitor screen resolution refresh hz scaling mirror arrange",
            controlType: "nav",
            iconName: "desktop_windows"
        },
        {
            route: "devices/input",
            section: "SYSTEM & DEVICES",
            title: "Input Devices",
            subtitle: "Cursor, mouse, touchpad, and keyboard layouts",
            keywords: "input cursor pointer theme size idle mouse sensitivity acceleration accel natural scroll left handed touchpad tap typing keyboard layout xkb repeat delay rate numlock",
            controlType: "nav",
            iconName: "mouse"
        },
        {
            route: "devices/network",
            section: "SYSTEM & DEVICES",
            title: "Network & Wi-Fi",
            subtitle: "Wi-Fi, ethernet, and VPN connections",
            keywords: "network wifi ethernet vpn internet connection wireless",
            controlType: "nav",
            iconName: "wifi"
        },
        {
            route: "devices/connected",
            section: "SYSTEM & DEVICES",
            title: "Connected devices",
            subtitle: "Bluetooth devices and pairing",
            keywords: "bluetooth devices pairing wireless headphones mouse keyboard",
            controlType: "nav",
            iconName: "devices"
        },
        {
            route: "devices/audio",
            section: "SYSTEM & DEVICES",
            title: "Audio & sound",
            subtitle: "App volume mixer and sound devices",
            keywords: "audio volume sound mixer sink microphone speaker output input",
            controlType: "nav",
            iconName: "volume_up"
        },
        {
            route: "plugins/manager",
            section: "PLUGINS",
            title: "Plugins",
            subtitle: "Manage shell plugins and extensions",
            keywords: "plugins extensions addons manage install",
            controlType: "nav",
            iconName: "extension"
        },
        {
            route: "about",
            section: "ABOUT",
            title: "About & Updates",
            subtitle: "System overview, hardware specs, shell version, and user profile",
            keywords: "about system overview user account profile avatar session username hostname uptime version commit shell dots update updates check hardware cpu gpu memory ram storage kernel firmware distro os specs github links docs",
            controlType: "nav",
            iconName: "info"
        }
    ]
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Modules.Hub.Components

// Central clock format shared across clock surfaces (AlarmTab ignores it)
ColumnLayout {
    Layout.fillWidth: true
    spacing: Math.round(2 * Theming.spacingMultiplier)

    HubSectionHeader {
        first: true
        text: "Clock"
    }

    ClockFormatIllustrator {
        first: true
        last: true
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import qs.Core
import qs.Components.Buttons

// Notes-dashboard icon button: Icon button with override colours
MatusIconButton {
    bgColor: active ? Theming.primary : Theming.primaryContainer
    hoverColor: Theming.primary
    hoverIconColor: Theming.primaryOn
    iconColor: active ? Theming.primaryOn : Theming.primaryContainerOn
    leapOnActiveHover: true
}

import QtQuick
import qs.Core

// Thin 1px horizontal divider line
Rectangle {
    width: parent.width
    height: 1
    color: Theming.withAlpha(Theming.outlineVariant, Theming.opacityHint)
}

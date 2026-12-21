# Quick Toggle Faces

This directory contains the presentation faces and supporting atomic controls for the Control Center Quick Toggles grid in Matushell.

All faces render purely from the normalized `tileState` contract passed down by [`QuickTogglePresentation.qml`](../QuickTogglePresentation.qml). They contain zero direct system service imports or backend state queries.

---

## Face Resolution Matrix

Face layouts are resolved deterministically based on grid footprint ($W \times H$) and toggle characteristics:

| Face | Grid Footprint | Condition / Trigger | Description |
| :--- | :--- | :--- | :--- |
| **`AdaptiveFace`** | $1\times 1$, $1\times 2$, $2\times 1$, $2\times 2$ | Default reflow footprint | Continuous smooth morphing between centered icon square and wide horizontal label reflow during live grid resizing gestures. |
| **`MetricFace`** | $H > 1$ (tall) | Hardware toggles with telemetry (`endpointType`: network, bluetooth, audio, mic) | Interactive `MaterialShape` indicating connection state, calibrated large digits, battery / signal percentage, and active device name. |
| **`BannerFace`** | $2\times 1$ | Expressive wide toggle (non-endpoint) | Variable-font weight transitions (`wght 400` $\to$ `wght 700`) and animated scalloped progress fill indicating quantitative levels. |
| **`ChipFace`** | $3+\times 1$ | Extra-wide banner | Left power icon spot, central label block, and a right-aligned On/Off toggle chip. |
| **`SpineFace`** | $1\times 3+$ | Tall vertical column | Top circular icon spot, vertical condensed slanted typography running down the column spine, and bottom interactive trigger. |
| **`PosterFace`** | $2\times 3+$ | Large feature card | Hero reading or multi-line headline typography cascading in with staggered animations upon state toggle. |

---

## Component Catalog

### 1. Presentation Faces

#### [`AdaptiveFace.qml`](AdaptiveFace.qml)
- **Used by**: Standard quick toggles in compact, square, or wide $1$-row and $2\times 2$ formats (e.g. DND, Night Light, Idle Inhibitor, Game Mode).
- **Behavior**: Uses [`MorphLayer.qml`](MorphLayer.qml) to interpolate icon size, position, and title/status text visibility continuously as the tile is resized in edit mode.

#### [`MetricFace.qml`](MetricFace.qml)
- **Used by**: Network, Bluetooth, Audio, and Mic when stretched vertically ($H > 1$).
- **Behavior**: Adapts layout across `tall`, `wide`, `narrow`, and `compact` settled bounds. Houses an animated `MaterialShape` (`Cookie9Sided`, `Clover4Leaf`, `SoftBurst`, or `Circle`), calibrated large digits (`displayMedium`), unit symbol, and single-line device label with a menu chevron.

#### [`BannerFace.qml`](BannerFace.qml)
- **Used by**: $2\times 1$ wide toggles with hero values or levels (e.g. Power Profile, Battery).
- **Behavior**: Features variable font weight morphing on state changes and an organic scalloped level fill bar for quantitative hero values.

#### [`ChipFace.qml`](ChipFace.qml)
- **Used by**: $3\times 1$ or wider toggles.
- **Behavior**: Provides distinct hit-testing: tapping the left [`PowerSpot.qml`](PowerSpot.qml) toggles state, while tapping the rest of the tile opens the associated configuration dialog.

#### [`SpineFace.qml`](SpineFace.qml)
- **Used by**: $1\times 3$ or taller single-column vertical tiles.
- **Behavior**: Displays the title running vertically down the spine using slanted, condensed typography (`wdth: 62`, `slnt: -10`), with an icon spot at the top and action trigger at the bottom.

#### [`PosterFace.qml`](PosterFace.qml)
- **Used by**: $2\times 3$ or larger feature tiles.
- **Behavior**: Features headline typography split across cascading lines that animate with staggered reveal triggers on state change.

---

### 2. Atomic Supporting Elements

- **[`PowerSpot.qml`](PowerSpot.qml)**: An isolated, rounded icon toggle button providing hover, press-down scale, and click feedback without triggering parent tile actions.
- **[`DialogArrow.qml`](DialogArrow.qml)**: An interactive circular badge with a chevron indicator (`arrow_forward` / `arrow_upward`) used to open secondary detail dialogs.
- **[`MorphLayer.qml`](MorphLayer.qml)**: A directional clipping wrapper that dissolves and translates child elements along the active resize axis during gestures.

---

## Normalized TileState Contract

All faces consume a read-only `tileState` object provided by `QuickTogglePresentation.qml`:

```javascript
{
    id: string,                   // Toggle identifier (e.g. "bluetooth", "network")
    name: string,                 // Primary title
    statusText: string,           // Secondary state description ("Connected", "Muted", "40%")
    icon: string,                 // Material Symbols icon name
    toggled: bool,                // Active toggle state
    available: bool,              // Service/hardware availability
    hasMenu: bool,                // Whether a detail dialog sheet exists
    endpointType: string,         // "network" | "bluetooth" | "audio" | "mic" | ""
    heroValue: string,            // Large numeric reading ("40", "LAN")
    heroUnit: string,             // Unit suffix ("%", "")
    heroLevel: real,              // Normalized level 0.0 - 1.0 (-1 if none)
    centerExpandedIcon: bool      // Whether tall footprints should center icon
}
```

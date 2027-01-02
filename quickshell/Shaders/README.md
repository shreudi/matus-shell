# GPU Fragment Shaders (`quickshell/Shaders/`)

## 1. Shader Catalog

GLSL fragment shaders (`frag/*.frag`) are compiled to Qt shader binaries (`qsb/*.frag.qsb`) and consumed by `ShaderEffect` items across the shell.

| Shader | Consumer | Purpose |
| :--- | :--- | :--- |
| `cava_bars.frag` | `quickshell/Modules/Background/BackgroundWidgets/Media/BackgroundVisualiser.qml` | Audio visualiser: capsule-top frequency bars (`styleMode` 0: linear, 1: centered mirrored with falling peak caps) |
| `cava_wave.frag` | `quickshell/Modules/Background/BackgroundWidgets/Media/BackgroundVisualiser.qml` | Audio visualiser: outlined wave / pure wave styles |
| `cava_glow.frag` | `quickshell/Modules/Background/BackgroundWidgets/Media/BackgroundVisualiser.qml` | Audio visualiser: ambient edge glow style (4-edge reactive glow) |
| `grid.frag` | `quickshell/Modules/Background/BackgroundWidgets/Components/WidgetGridLines.qml` | Interactive desktop widget grid snapping overlay |
| `loupe.frag` | `quickshell/Modules/AreaPicker/ColorPicker/ColorPickerOverlay.qml` | Magnifying loupe and pixel crosshairs for color picking |
| `lockripple.frag` | `quickshell/Modules/Lockscreen/Components/LockRippleEffect.qml` | Expanding unlock ripple wavefront over the lock surface |
| `lockvignette.frag` | `quickshell/Modules/Lockscreen/LockscreenSurface.qml` | Radial vignette behind the lock screen content |
| `ripple.frag` | `quickshell/Components/Visual/MatusRipple.qml` | Expanding press ripple clipped to per-corner rounded rect |
| `blobfield.frag` | `quickshell/Modules/UnifiedShell/BlobField.qml` | One-pass SDF blob field for the shell chrome silhouettes (frame ring, bar, drawers, popouts, sidebar, island): per-corner rounded-box shapes, smooth-union through selective joins, inverted-rect frame member, analytical Gaussian CDF (`erfc`) drop shadow, `fwidth` AA, premultiplied out |
| `blobfield.frag` (`-DFIELD_LIQUID` → `blobfield_liquid.frag.qsb`) | `quickshell/Modules/UnifiedShell/BlobField.qml` | Liquid Glass variant of `blobfield.frag`: pre-blurred wallpaper refraction, chromatic dispersion, clash veil, IGN dither, and 3-layer directional specular rim |
| `liquidglass.frag` | `quickshell/Components/Visual/MatusLiquidGlass.qml` | Single-pass SDF-clipped refractive Liquid Glass shader for standalone floating cards, modals, windows, and OSD pills |
| `snipdim.frag` | `quickshell/Modules/AreaPicker/AreaPickerOverlay.qml` | Dim scrim with rounded selection cutout for screen snipping |
| `waveslider.frag` | `quickshell/Components/Sliders/MatusWaveSlider.qml` | Single-pass GPU wave seek track with flatten-on-pause |
| `liquidshape.frag` | `quickshell/Components/Visual/LiquidShape.qml` | Liquid level inside an M3 expressive shape mask |
| `liquidband.frag` | `quickshell/Modules/Bar/Popout/PowerProfile/Components/LiquidBand.qml` | Liquid wave fill masked by an in-shader rounded-rect SDF (no mask FBO) |
| `spokehalo.frag` | `quickshell/Modules/Bar/Popout/Dashboard/Components/VinylDisc.qml` | Audio-reactive radial spoke halo |
| `discart.frag` | `quickshell/Modules/Bar/Popout/Dashboard/Components/VinylDisc.qml` | Circular album art crop |
| `wavydivider.frag` | `quickshell/Components/Visual/MatusWavyDivider.qml` | Flowing sinusoidal divider line (animated SDF wave) |
| `wavyprogress.frag` | `quickshell/Components/Visual/MatusCircularProgress.qml` (`Type.Wavy`) | Wavy circular progress ring (SDF arc, sine-modulated radius) |
| `progressring.frag` | `quickshell/Modules/Bar/Island/Bubbles/BubbleProgressRing.qml`, `quickshell/Modules/Bar/Widgets/MediaPlayer.qml` | Analytical SDF progress ring (`mode` 0: stroke arc, 1: gapped outline ring, 2: filled pie wedge) |
| `karaoke_word.frag` | `quickshell/Modules/Bar/Island/Widgets/IslandMedia.qml`, `quickshell/Modules/Bar/Popout/Dashboard/Music/LyricsLine.qml` | Feathered karaoke sweep highlight across the active lyric row with leading-edge shimmer |

---

## 2. Compilation Instructions

Rebuild all `.qsb` binaries after editing any `.frag` file:

```bash
./scripts/internal/compile-shaders.sh
```

---

## 3. Shader Development Rules & Gotchas

1. **Header Uniforms:** Every `.frag` must start with `mat4 qt_Matrix; float qt_Opacity;` in its uniform block. Qt injects those two; all custom uniforms follow.
2. **Premultiplied Colors:** QML `color` uniforms arrive already premultiplied by their alpha. Never multiply `.rgb` by `.a` again; scale the whole `vec4` by coverage instead.
3. **Premultiplied Output:** Output fragment color must be premultiplied alpha, with `blending: true` on the consuming `ShaderEffect`.
4. **GLSL ES 1.00 Compatibility:** At runtime Qt may pick the GLSL ES 1.00 variant of the qsb, and the GPU driver (unlike qsb/glslang) strictly rejects ES 1.00 violations there. GLSL ES 1.00 has no `min`/`max`/`clamp` integer overloads and no `%` operator — use ternary operators for integer comparisons and `mod(float(i), 2.0)` for parity. See `cava_wave.frag`'s ternary clamping pattern.

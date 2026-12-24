# Matus

**matus-shell**: an endlessly customisable [Hyprland](https://hyprland.org/) desktop shell built with [Quickshell](https://quickshell.outfoxxed.me/) and QML. Designed to stay true to Material Design 3 Expressive, with fluid motion and colors pulled straight from your wallpaper through [Matugen](https://github.com/InioX/matugen).

## Requirements

- [Quickshell](https://quickshell.outfoxxed.me/) (QML shell framework)
- [Hyprland](https://hyprland.org/) (Wayland compositor)
- [Matugen](https://github.com/InioX/matugen) (Material You color generator)
- `qt6-m3shapes-git` (M3 shapes)
- `google-sans-flex` font
- `material-symbols-rounded` icon font

## Installation (Arch Linux)

Install `matus-shell-git` from the AUR:

```bash
paru -S matus-shell-git
# or
yay -S matus-shell-git
```

This installs:

- `/usr/bin/matus`: Go backend daemon and CLI
- `/etc/xdg/quickshell/matus/`: Quickshell QML shell and compiled shaders (`qs -c matus`)
- `/usr/share/fonts/matus/`: bundled `GoogleSansFlex` and `TitanOne` fonts

### Manual Installation (other distros)

On non-Arch distributions, install the dependencies below using your distro's package manager (package names vary by distro), then build and symlink `matus-shell` into your home directory.

#### Dependencies

Core:
- Shell & compositor - `quickshell`, `hyprland`, `matugen`, `m3shapes` (built below)
- Qt6 - `qt6-base`, `qt6-declarative`, `qt6-multimedia`, `qt6-svg`, `qt6-wayland`
- System & portals - `pipewire`, `wireplumber`, `libpulse`, `networkmanager`, `bluez`, `polkit`, `fontconfig`, `libnotify`, `gnome-keyring`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `xdg-utils`, `gsettings-desktop-schemas`
- Utilities - `wl-clipboard`, `wl-clip-persist`, `cliphist`, `slurp`, `swappy`, `gpu-screen-recorder`, `ffmpeg`, `brightnessctl`, `ddcutil`, `cpupower`, `cava`, `hyprsunset`, `jq`, `libqalculate`, `pciutils`, `yad`, `trash-cli`, `git`, `fish`, `foot`, `thunar`
- Fonts & icons - `ttf-material-symbols-variable`, `ttf-jetbrains-mono-nerd`, `noto-fonts-emoji`, `papirus-icon-theme`, `yamis-icon-theme`, `bibata-cursor-theme`
- Wallpapers - `skwd-deck`, `skwd-paper`

Build:
- Go backend - `go`
- Shaders - `qt6-shadertools`
- `m3shapes` plugin - `git`, `cmake`, `ninja`, C++20 compiler, Qt6 dev headers (`Core`, `Quick`, `Qml`, `ShaderTools`)

Optional:
- Theming - `adw-gtk-theme`, `darkly`, `papirus-folders`, `python-materialyoucolor`, `qtengine`
- `matus-dots` tools - `kitty`, `yazi`, `fastfetch`, `eza`, `fzf`, `zoxide`, `lazygit`, `figlet`
- Wallpaper Engine - `skwd-deck-steamworks`

#### Steps

```bash
git clone --recurse-submodules https://github.com/shreudi/matus-shell.git
cd matus-shell
make install-m3shapes   # builds and installs M3Shapes into ~/.local/lib/qt6/qml/M3Shapes
make install            # builds shaders + matus binary and creates user-local symlinks
matus doctor            # verify dependencies, fonts, shaders, and runtime health
```

Make sure `~/.local/bin` is on your `$PATH`. `make install` creates symlinks without `sudo`:

- `~/.local/bin/matus` -> `<repo>/backend/bin/matus`
- `~/.config/quickshell/matus` -> `<repo>/quickshell`
- `~/.local/share/fonts/matus/{GoogleSansFlex.ttf,TitanOne-Regular.ttf,LucidPoster.ttf}` -> `<repo>/quickshell/assets/fonts/...`

> **Note:** `matus run` wires `QML_IMPORT_PATH` automatically. If you invoke `qs -c matus` directly instead of `matus run`, set:
>
> ```bash
> export QML_IMPORT_PATH="$HOME/.local/lib/qt6/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
> ```

To update a manual install later:

```bash
git pull && make build
```

To remove the user-local symlinks and `~/.local/lib/qt6/qml/M3Shapes`:

```bash
make uninstall
```

## Running the shell

Start the shell and Go daemon through the `matus` CLI.

```bash
matus run        # on current terminal
matus run -d     # detached in the background
matus run -v     # verbose logging
matus restart    # restart daemon and shell in the background
matus kill       # stop daemon and shell
matus doctor     # check dependencies, fonts, shaders, and runtime health
```

## Dotfiles (optional)

matus works on its own, so the [extra dotfiles](https://github.com/shreudi/matus-dots) are completely optional. `matus setup` installs them and backs up your existing files, backups are created in `~/.config/matushell/backups`:

```bash
matus setup                    # interactive TUI
matus setup --all              # install everything
matus setup --only hypr,matugen,kitty
matus setup --with-tapes       # include tapes config (if installed on $PATH)
matus setup --dry-run          # preview changes without writing
```

If you prefer to skip `matus setup` and keep your own Hyprland config, add the layer rules and binds below manually.

<details>
<summary>Manual Hyprland layer rules and binds (Lua)</summary>

Adapted from [`dots/hypr/shell/matus.lua`](dots/hypr/shell/matus.lua) with the default keybinds from [`dots/hypr/variables.lua`](dots/hypr/variables.lua). Adjust the keys to fit your setup.

```lua
-- Flags
local locked           = { locked = true }
local release          = { release = true }
local locked_repeating = { locked = true, repeating = true }

---- Layer rules ----
hl.layer_rule({ match = { namespace = "^matushell:.*" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^skwd-paper.*" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^skwd-wall.*" }, no_anim = true })
hl.layer_rule({ name = "matushell-blur", match = { namespace = "^matushell:.*" }, blur = false, ignore_alpha = 0.0 })
hl.layer_rule({
    match = { namespace = "^matushell:(reservation|wallpaper|screencorners|bgwidgets|snip|colorpicker|notifimagecache|adaptiveshadow|overview)$" },
    blur = false,
})
hl.layer_rule({
    name = "matushell-overview",
    match = { namespace = "^matushell:overview$" },
    blur = false,
    no_anim = true,
    ignore_alpha = 0.0,
})

---- Panels ----
hl.bind("SUPER + Tab", hl.dsp.global("matushell:overview"))
hl.bind("SUPER + H", hl.dsp.global("matushell:hub"))
hl.bind("SUPER + N", hl.dsp.global("matushell:notificationView"))
hl.bind("SUPER + ALT + C", hl.dsp.global("matushell:controlCenter"))
hl.bind("SUPER + L", hl.dsp.global("matushell:lock"))
hl.bind("CTRL + ALT + Delete", hl.dsp.global("matushell:powerMenu"))
hl.bind("SUPER + ALT + E", hl.dsp.global("matushell:editModeToggle"))

-- Launcher fires on Super release
hl.bind("SUPER + Super_L", hl.dsp.global("matushell:launcher"), release)

---- Popouts and toggles ----
hl.bind("SUPER + ALT + M", hl.dsp.global("matushell:mediaPlayer"))
hl.bind("SUPER + ALT + S", hl.dsp.global("matushell:systemMonitor"))
hl.bind("SUPER + ALT + D", hl.dsp.exec_cmd("matus shell dnd toggle"))
hl.bind("SUPER + ALT + G", hl.dsp.global("matushell:toggleGamemode"))
hl.bind("SUPER + ALT + I", hl.dsp.exec_cmd("matus shell keepawake toggle"))
hl.bind("SUPER + ALT + T", hl.dsp.global("matushell:themeToggle"))
hl.bind("SUPER + SHIFT + W", hl.dsp.global("matushell:wallpaperCarousel"))

---- Clipboard and emoji ----
hl.bind("SUPER + V", hl.dsp.global("matushell:clipboard"))
hl.bind("SUPER + Period", hl.dsp.global("matushell:emoji"))

---- Capture ----
hl.bind("SUPER + SHIFT + C", hl.dsp.global("matushell:colorPicker"))
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("matus screenshot -r"))
hl.bind("Print", hl.dsp.exec_cmd("matus screenshot"), locked)
hl.bind("SUPER + ALT + R", hl.dsp.exec_cmd("matus record"))

---- Brightness and volume via the shell OSD ----
hl.bind("XF86MonBrightnessUp", hl.dsp.global("matushell:brightnessUp"), locked_repeating)
hl.bind("XF86MonBrightnessDown", hl.dsp.global("matushell:brightnessDown"), locked_repeating)
hl.bind("SUPER + ALT + right", hl.dsp.global("matushell:brightnessUp"), locked_repeating)
hl.bind("SUPER + ALT + left", hl.dsp.global("matushell:brightnessDown"), locked_repeating)
hl.bind("SUPER + ALT + up", hl.dsp.global("matushell:volumeUp"), locked_repeating)
hl.bind("SUPER + ALT + down", hl.dsp.global("matushell:volumeDown"), locked_repeating)
```

</details>

## Updating

`matus update` upgrades the package with `paru`/`yay`, optionally pulls the latest `matus-dots`, and restarts the daemon.

```bash
matus update                 # interactive TUI
matus update --no-dots       # package only
matus update --skip-pkg --dots
```

## Development

```bash
git clone --recurse-submodules https://github.com/shreudi/matus-shell
cd matus-shell
make run          # builds Go backend + shaders and runs ./quickshell/shell.qml
matus run --dev   # alternative: run detatched from a local checkout directly
```

## License

Licensed under the [GNU General Public License v3.0](LICENSE).

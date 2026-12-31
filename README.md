# Matus

**matus-shell**: an endlessly customisable [Hyprland](https://hyprland.org/) desktop shell built with [Quickshell](https://quickshell.outfoxxed.me/) and QML. Designed to stay true to Material Design 3 Expressive, with fluid motion and colors pulled straight from your wallpaper through [Matugen](https://github.com/InioX/matugen).

## Installation

<h4>
  <sub><img src="https://cdn.simpleicons.org/archlinux/white" height="20" width="20"></sub>
  Arch Linux (AUR)
  <a href="https://aur.archlinux.org/packages/matus-shell-git"><img alt="AUR Version" src="https://img.shields.io/aur/version/matus-shell-git?color=brightgreen&label=" align="right"></a>
</h4>

<details>
<summary>Click to expand</summary>

<p>

```bash
paru -S matus-shell-git
# or
yay -S matus-shell-git
```

Installs:

- `/usr/bin/matus`: Go backend daemon and CLI
- `/etc/xdg/quickshell/matus/`: Quickshell QML shell and compiled shaders (`qs -c matus`)
- `/usr/share/fonts/matus/`: bundled `GoogleSansFlex` and `TitanOne` fonts

</p>

</details>

<h4>
  <sub><img src="https://cdn.simpleicons.org/nixos/white" height="20" width="20"></sub>
  NixOS (Flakes)
</h4>

<details>
<summary>Click to expand</summary>

<p>

### Try it directly

```bash
nix run github:shreudi/matus-shell
```

### Add as a flake input

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    matus-shell.url = "github:shreudi/matus-shell";
    # Optional: share your nixpkgs pin
    # matus-shell.inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

### Home Manager module

```nix
{
  imports = [ inputs.matus-shell.homeManagerModules.default ];

  programs.matus-shell = {
    enable = true;
    fonts.enable = true;    # bundled fonts
    themes.enable = false;  # optional icon/cursor themes
    systemd.enable = false; # start as a user service if you prefer that over hyprland exec
    dots.components = [];   # packages for matus-dots you want to add (e.g. [ "matugen" "fish" ])
  };
}
```

### NixOS module

```nix
{
  imports = [ inputs.matus-shell.nixosModules.default ];

  programs.matus-shell = {
    enable = true;
    fonts.enable = true;  # bundled fonts
    dots.components = []; # packages for matus-dots you want to add (e.g. [ "matugen" "fish" ])
  };
}
```

> **System prerequisites:** Make sure the following host-level options are enabled in your NixOS configuration (this flake only installs packages, not system services or groups):
>
> ```nix
> programs.hyprland.enable = true;
> services.pipewire.enable = true;
> services.pipewire.wireplumber.enable = true;
> networking.networkmanager.enable = true;
> security.polkit.enable = true;
> hardware.bluetooth.enable = true;
> services.gnome.gnome-keyring.enable = true;
> programs.gpu-screen-recorder.enable = true;
> hardware.i2c.enable = true;
> xdg.portal.enable = true;
> xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
> users.users.<name>.extraGroups = [ "input" "i2c" ];
>
> # Optional (matugen gtk live gsettings updates)
> programs.dconf.enable = true;
> ```

</p>

</details>

<h4>
  <sub><img src="https://cdn.simpleicons.org/linux/white" height="20" width="20"></sub>
  Manual (other distros)
</h4>

> [!IMPORTANT]
> Make sure `~/.local/bin` is on your `$PATH` if you install manually.

<details>
<summary>Click to expand</summary>

<p>

### Install the dependencies via your distro's package manager (package names vary):

**Core**

- Shell & compositor - `quickshell`, `hyprland`, `matugen`
- Qt6 - `qt6-base`, `qt6-declarative`, `qt6-multimedia`, `qt6-svg`, `qt6-wayland`
- System & portals - `pipewire`, `wireplumber`, `libpulse`, `networkmanager`, `bluez`, `polkit`, `fontconfig`, `libnotify`, `gnome-keyring`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `xdg-utils`, `gsettings-desktop-schemas`
- Utilities - `wl-clipboard`, `wl-clip-persist`, `cliphist`, `slurp`, `swappy`, `gpu-screen-recorder`, `ffmpeg`, `brightnessctl`, `ddcutil`, `cpupower`, `cava`, `hyprsunset`, `jq`, `libqalculate`, `pciutils`, `yad`, `trash-cli`, `git`
- Fonts & icons - `ttf-material-symbols-variable`, `ttf-jetbrains-mono-nerd`, `noto-fonts-emoji`, `papirus-icon-theme`, `yamis-icon-theme`, `bibata-cursor-theme`
- Wallpapers - `skwd-deck`, `skwd-paper`

**Build**

- Go backend - `go`
- Shaders - `qt6-shadertools`
- QML plugin (m3shapes) - `git`, `cmake`, `ninja`, `g++` / `gcc-c++`, `qt6-base-dev`, `qt6-declarative-dev`, `qt6-shadertools-dev`

**Optional**

- Theming - `adw-gtk-theme`, `darkly`, `papirus-folders`, `python-materialyoucolor`, `qtengine`
- `matus-dots` tools - `kitty`, `foot`, `fish`, `thunar`, `btop`, `yazi`, `fastfetch`, `eza`, `fzf`, `zoxide`, `lazygit`, `figlet`
- Wallpaper Engine - `skwd-deck-steamworks`
- Area picker OCR - `tesseract`, `tesseract-data-eng`

### Once all dependencies are installed, clone the repo and install the shell:

```bash
git clone --recurse-submodules https://github.com/shreudi/matus-shell.git
cd matus-shell
make install
```

`make install` symlinks:

- `~/.local/bin/matus` -> `<repo>/backend/bin/matus`
- `~/.config/quickshell/matus` -> `<repo>/quickshell`
- `~/.local/share/fonts/matus/{GoogleSansFlex.ttf,TitanOne-Regular.ttf}` -> `<repo>/quickshell/assets/fonts/...`

### Update and uninstall (manual)

Update with

```bash
git pull && make build
```

Uninstall with

```bash
make uninstall
```

</p>

</details>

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
matus setup --with-tapes       # using tapes (auto-installs if missing)
```

If you prefer to skip `matus setup` and keep your own Hyprland config, add the layer rules and binds below manually.

<details>
<summary>Manual Hyprland layer rules and binds (Lua)</summary>

<p>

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

</p>

</details>

## Updating

`matus update` does system update **(Arch only)**, optionally pulls the latest `matus-dots`, and restarts the shell.

```bash
matus update                 # interactive TUI
matus update --no-dots       # package only
matus update --skip-pkg      # dots only
```

## Development

```bash
git clone --recurse-submodules https://github.com/shreudi/matus-shell
cd matus-shell
make run          # builds and runs the shell
matus run --dev   # alternative: run detatched from local build
```

## Community

Need help? Found a bug? Or just want to chat xD, Join our discord server [Matus](https://discord.gg/cqfYA2FuGh)

## License

Licensed under the [GNU General Public License v3.0](LICENSE).

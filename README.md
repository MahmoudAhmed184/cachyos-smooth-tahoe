# cachyos-smooth-tahoe

A clean, dark charcoal KDE Plasma 6 and Dolphin setup for CachyOS. No background theme daemons, no second dock, and built to stay light on memory and smooth on high-refresh laptop displays.

## Screenshots

**Bottom bar**
![Bottom 5-pill bar](assets/previews/bar.png)

**Dolphin**
![Dolphin](assets/previews/dolphin.png)

**System Settings**
![System Settings](assets/previews/systemsettings.png)

**Alacritty**
![Alacritty](assets/previews/alacritty.png)

**Ark**
![Ark](assets/previews/ark.png)

**Kvantum Manager**
![Kvantum Manager](assets/previews/kvantum.png)

**Icons and avatar**
![MacTahoe-dark icons and avatar](assets/previews/icons.png)

## Colors

Everything uses neutral dark grays (equal red, green, and blue values) with subtle white borders and a contrast-safe accent color.

| Where | Color |
| --- | --- |
| Main windows, Dolphin view, System Settings, titlebars | `#1E1E1E` |
| Sidebars and Dolphin Places | `#242424` |
| Cards, menus, dialogs, tooltips | `#2B2B2B` |
| Inputs, path bar, toolbar buttons, inactive selections | `#333333` |
| Bottom bar pills / Alacritty | `#1E1E1E` translucent (`0.72` / `0.74`) |
| Hover states and tray icon pills | `rgba(255, 255, 255, 0.09)` |
| Outer borders / inner dividers | `rgba(255, 255, 255, 0.12)` / `0.07` |
| Main text / muted text / disabled text | `#F2F2F2` / `#9A9A9A` / `#666666` |

## What it changes

- **Bottom bar:** One 58 px floating bar built with `plasma6-applets-panel-colorizer`. Five translucent pills hold Kickoff (monochrome CachyOS logo), media controls, pinned/open app icons, the system tray (with neutral per-icon hover pills), and the clock.
- **Clock and media widgets:** Lightweight custom plasmoids under `configs/plasma/plasmoids/`. No background polling while closed; album art refreshes properly when browsers reuse temporary artwork files.
- **Plasma, Kvantum, and GTK:** Matches `WhiteSur-dark`, `WhiteSurDark.colors`, `WhiteSurDark` Kvantum, GTK 3/4, `xsettingsd`, Alacritty, and Zed to the same neutral charcoal palette. Menus are compact and animations are tuned to feel snappy together (`50 ms` out-cubic).
- **Dolphin:** Uses its own `WhiteSurDarkDolphin` Kvantum theme so the titlebar and toolbar share the exact same shade and translucency with no horizontal line between them. Toolbar keeps Back, Forward, Location Bar, Search, View Settings, and Menu as clean grouped buttons without noisy dropdown arrows. Uses fixed-size rounded tabs, hides the menu bar, status bar, and zoom slider, and keeps only the Places sidebar open by default (`F7`, `F11`, and `F4` still toggle the other panels).
- **Windows and blur:** Klassy handles right-side `IAX` buttons and rounded corners. `better_blur_dx` stays neutral (no color boost or grain) and stays turned off on System Settings so scrolling stays fast. `kwin4_effect_shapecorners` rounds floating windows and turns off when tiled, maximized, or fullscreen.
- **Icons and avatar:** `icons/apply-mactahoe-dark.sh` installs `MacTahoe-dark` locally, adds dark-plate icons for common apps, keeps every folder the same sky-blue, fixes mismatched icon sizes, and includes a monochrome Kickoff icon. `scripts/generate-avatar.py` draws a simple dark monogram avatar with a matching accent ring.
- **Optional configs:** `configs/zed/settings.example.json` keeps Zed dark and disables built-in AI features, telemetry, and auto-updates.

## Switching accent colors

`scripts/smooth-recolor` (installed to `~/.local/bin/smooth-recolor`) updates the accent color across Plasma, Kvantum, both widgets, GTK 3/4, libadwaita, Alacritty, Zed, icons, and your avatar ring. Every preset and custom color keeps text readable (at least `4.5:1` contrast) on buttons and selected rows.

```bash
smooth-recolor --list-presets
smooth-recolor --preset graphite
smooth-recolor --preset orange
smooth-recolor --accent '#6d7cff'
smooth-recolor --preset blue
smooth-recolor --verify
```

Available presets:

| Preset | Accent | Fill | Text on fill |
| --- | --- | --- | --- |
| `blue` (default) | `#0091FF` | `#0078D4` | `#FFFFFF` |
| `graphite` | `#737373` | `#737373` | `#FFFFFF` |
| `indigo` | `#6D7CFF` | `#5264FF` | `#FFFFFF` |
| `orange` | `#FF9230` | `#FF9230` | `#141414` |
| `green` | `#30D158` | `#30D158` | `#141414` |
| `rose` | `#FF375F` | `#ED002F` | `#FFFFFF` |

Add `--dry-run` to preview changes without touching files, `--no-icons` to leave icons alone, or `--no-avatar` to keep your current avatar. Restart open GTK apps to see the new color there.

## Packages

`install.sh` installs only these packages:

- **pacman:** `ark`, `inter-font`, `kio-admin`, `kvantum`
- **AUR:** `klassy-bin`, `kwin-effect-rounded-corners-git`, `kwin-effects-better-blur-dx`, `plasma6-applets-panel-colorizer`

`packages/optional-baseline-apps.txt` lists a few optional extras (`alacritty`, `zed`, `spectacle`, `ripgrep`, `ripgrep-all`, `ttf-hack`) that `install.sh` skips.

## Install

Run as your normal user (not `sudo`):

```bash
git clone https://github.com/MahmoudAhmed184/cachyos-smooth-tahoe.git
cd cachyos-smooth-tahoe

./install.sh --dry-run
./install.sh --initials AB
```

Useful flags:
- `--dry-run` — print what would happen without making changes
- `--skip-packages` — copy themes and configs without running `pacman` or `paru`
- `--skip-icons` — skip cloning and building `MacTahoe-dark`
- `--scale 1.25` — override the detected display scale
- `--initials AB` — initials for your avatar
- `--accent indigo` — apply a preset or `#rrggbb` color right away

`install.sh` leaves an existing `~/.config/zed/settings.json` alone; copy anything you want from `configs/zed/settings.example.json`.

After installing, log out and back in once so KWin picks up the new icon theme for app launch animations. You can check everything anytime with:

```bash
./scripts/verify.sh
```

## Adjusting for another laptop

- **Display scale:** `install.sh` reads your monitor scale from `kscreen-doctor -o`. If you change scale later, update `Scale` in `~/.config/kwinrc`, `gtk-xft-dpi` in GTK 3/4 `settings.ini`, and `Gdk/UnscaledDPI` in `~/.config/xsettingsd/xsettingsd.conf`.
- **Sizes:** `thickness=58` and `cursorSize=24` fit 1440p laptops nicely. On 1080p, `thickness=50-54` and Dolphin icon/preview size `80-96` usually feel better. On 4K, try `cursorSize=32`.
- **GPUs:** Older integrated GPUs can drop `BlurStrength` to `5-7`, or turn off `translucent_windows` and `blurring` in Kvantum while leaving blurred menus on. AMD GPUs usually handle `BlurStrength=11-13` easily. This repo does not touch NVIDIA, PRIME, or boot configs.
- **Lower refresh rates:** For `60 Hz` displays, try `AnimationDurationFactor=0.5`, panel colorizer `animationDuration=100`, and GTK `transition-duration: 100ms`. Keep Kvantum `animate_states=false` (otherwise it hardcodes slow `200 ms` fades).
- **Fonts and touchpad:** Touchpad and keyboard layout configs are left out because they vary by laptop. Alacritty uses `Hack`; swap it for a Nerd Font if you want prompt glyphs.

## Good to know

- Dolphin's Places sidebar draws its own spacing and full-width selection in C++, so a Kvantum theme cannot turn it into a floating rounded card or move the window buttons into the toolbar row.
- System Settings can hesitate the very first time you open a page after an update while Qt caches its QML files. Turning off blur fixes the scrolling lag.
- Kvantum shares one arrow setting across toolbar buttons with popups, so arrows stay off to keep Back and Forward clean.

## Rollback

`install.sh` backs up every file it replaces to `~/Backups/pre-smooth-tahoe-<timestamp>/dotfiles-backup.tar.zst`. To restore them:

```bash
systemctl --user stop plasma-plasmashell.service
tar --zstd -xpf ~/Backups/pre-smooth-tahoe-<timestamp>/dotfiles-backup.tar.zst -C "$HOME"
rm -rf "$HOME/.cache/plasma"* "$HOME/.cache/icon-cache.kcache" "$HOME/.cache/ksycoca6"*
kbuildsycoca6 --noincremental
qdbus6 org.kde.KWin /KWin reconfigure
systemctl --user start plasma-plasmashell.service
```

## Credits

- [vinceliuice/MacTahoe-icon-theme](https://github.com/vinceliuice/MacTahoe-icon-theme)
- [vinceliuice/WhiteSur-kde](https://github.com/vinceliuice/WhiteSur-kde)
- [Klassy](https://github.com/paulmcauley/klassy)
- [KDE-Rounded-Corners](https://github.com/matinlotfali/KDE-Rounded-Corners) and [kwin-effects-better-blur-dx](https://github.com/xarblu/kwin-effects-better-blur-dx)
- [plasma-panel-colorizer](https://github.com/luisbocanegra/plasma-panel-colorizer)

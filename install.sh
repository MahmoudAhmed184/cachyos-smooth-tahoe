#!/usr/bin/env bash
set -euo pipefail

# Safe installer for cachyos-smooth-tahoe.
# Run WITHOUT sudo (sudo is invoked only by pacman / paru when installing packages).
#
# Flags:
#   --dry-run         Print actions without making any changes
#   --skip-packages   Skip pacman / AUR package installs
#   --skip-icons      Skip cloning & building MacTahoe-dark
#   --scale <float>   Override Xwayland & GTK Xft scale (default: auto-detect or 1.0)
#   --initials <AA>   Monogram initials for ~/.face.icon (saved for later recolors)
#   --accent <color>  Accent after install: preset name or #rrggbb (default: blue baseline)

if [ "${EUID:-$(id -u)}" -eq 0 ]; then
  echo "ERROR: Do NOT run install.sh with sudo." >&2
  exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0
SKIP_PKGS=0
SKIP_ICONS=0
SCALE_ARG=""
INITIALS=""
ACCENT_ARG=""

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --skip-packages) SKIP_PKGS=1 ;;
    --skip-icons) SKIP_ICONS=1 ;;
    --scale) shift; SCALE_ARG="${1:-}" ;;
    --initials) shift; INITIALS="${1:-}" ;;
    --accent) shift; ACCENT_ARG="${1:-}" ;;
    -h|--help)
      sed -n '4,13p' "$0"
      exit 0
      ;;
    *) echo "Unknown flag: $1" >&2; exit 1 ;;
  esac
  shift
done

run() {
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

# Detect display scale from kscreen-doctor (fallback 1.0)
if [ -n "$SCALE_ARG" ]; then
  SCALE="$SCALE_ARG"
else
  SCALE="$(kscreen-doctor -o 2>/dev/null | sed -E 's/\x1b\[[0-9;]*m//g' | sed -n 's/.*Scale: *\([0-9.]*\).*/\1/p' | head -n 1 || true)"
  [ -z "$SCALE" ] && SCALE="1.0"
fi
XFT_DPI="$(python3 -c "print(int(round(96 * float('$SCALE') * 1024)))")"
STAMP="$(date +%Y-%m-%d_%H%M%S)"
BACKUP_DIR="$HOME/Backups/pre-smooth-tahoe-$STAMP"

echo "Detected scale: $SCALE (gtk-xft-dpi=$XFT_DPI)"
echo "Backup directory: $BACKUP_DIR"

# 1. Backup existing configs first
echo "[1/7] Backing up existing dotfiles..."
if [ "$DRY_RUN" -eq 0 ]; then
  mkdir -p "$BACKUP_DIR"
  TARGETS=(
    .config/kdeglobals .config/kwinrc .config/kcminputrc .config/plasmarc
    .config/plasmashellrc .config/plasma-org.kde.plasma.desktop-appletsrc
    .config/dolphinrc .config/arkrc .config/kscreenlockerrc .config/spectaclerc
    .config/baloofileinformationrc .config/klassy .config/Kvantum
    .config/gtk-3.0 .config/gtk-4.0 .config/xsettingsd .gtkrc-2.0
    .config/alacritty/alacritty.toml .config/zed/themes/smooth-smoked-glass.json
    .config/smooth-theme .local/share/user-places.xbel .local/share/kxmlgui5/dolphin
  )
  PRESENT=()
  for t in "${TARGETS[@]}"; do
    [ -e "$HOME/$t" ] && PRESENT+=("$t")
  done
  if [ "${#PRESENT[@]}" -gt 0 ]; then
    tar --zstd -cpf "$BACKUP_DIR/dotfiles-backup.tar.zst" -C "$HOME" "${PRESENT[@]}"
  fi
fi

# 2. Install packages
if [ "$SKIP_PKGS" -eq 0 ]; then
  echo "[2/7] Installing pacman & AUR packages..."
  mapfile -t PACMAN_PKGS < <(grep -vE '^\s*(#|$)' "$REPO_DIR/packages/pacman.txt")
  mapfile -t AUR_PKGS < <(grep -vE '^\s*(#|$)' "$REPO_DIR/packages/aur.txt")
  if [ "${#PACMAN_PKGS[@]}" -gt 0 ]; then
    run sudo pacman -S --needed "${PACMAN_PKGS[@]}"
  fi
  if [ "${#AUR_PKGS[@]}" -gt 0 ]; then
    if command -v paru >/dev/null 2>&1; then
      run paru -S --needed --removemake --cleanafter "${AUR_PKGS[@]}"
    elif command -v yay >/dev/null 2>&1; then
      run yay -S --needed --removemake --cleanafter "${AUR_PKGS[@]}"
    else
      echo "WARN: Neither paru nor yay found. Install AUR packages manually: ${AUR_PKGS[*]}" >&2
    fi
  fi
else
  echo "[2/7] Skipping package installs (--skip-packages)"
fi

# 3. Stop plasmashell before writing applet/theme configs
echo "[3/7] Stopping plasma-plasmashell.service..."
run systemctl --user stop plasma-plasmashell.service || true
if [ "$DRY_RUN" -eq 0 ]; then
  trap 'systemctl --user start plasma-plasmashell.service >/dev/null 2>&1 || true' EXIT
fi

# 4. Copy themes, plasmoids, wallpaper, and configs (expanding __HOME__ & __SCALE__)
echo "[4/7] Installing themes, plasmoids, wallpaper, and configs..."
if [ "$DRY_RUN" -eq 0 ]; then
  mkdir -p "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots" \
           "$HOME/.local/share/color-schemes" \
           "$HOME/.local/share/plasma/desktoptheme" \
           "$HOME/.local/share/plasma/plasmoids" \
           "$HOME/.local/share/kxmlgui5/dolphin" \
           "$HOME/.config/klassy" "$HOME/.config/Kvantum" \
           "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" \
           "$HOME/.config/xsettingsd" "$HOME/.config/alacritty" \
           "$HOME/.config/zed/themes"

  cp -f "$REPO_DIR/assets/smooth-glass-wave.png" "$HOME/Pictures/Wallpapers/"
  cp -rf "$REPO_DIR/configs/plasma/desktoptheme/WhiteSur-dark" "$HOME/.local/share/plasma/desktoptheme/"
  cp -rf "$REPO_DIR/configs/plasma/plasmoids/local.smooth.clock" "$HOME/.local/share/plasma/plasmoids/"
  cp -rf "$REPO_DIR/configs/plasma/plasmoids/local.smooth.media" "$HOME/.local/share/plasma/plasmoids/"
  cp -f "$REPO_DIR/configs/color-schemes/WhiteSurDark.colors" "$HOME/.local/share/color-schemes/"
  cp -f "$REPO_DIR/configs/kxmlgui5/dolphin/dolphinui.rc" "$HOME/.local/share/kxmlgui5/dolphin/"
  cp -f "$REPO_DIR/configs/klassy/klassyrc" "$HOME/.config/klassy/"
  cp -f "$REPO_DIR/configs/kvantum/kvantum.kvconfig" "$HOME/.config/Kvantum/"
  rm -rf "$HOME/.config/Kvantum/WhiteSurDark" "$HOME/.config/Kvantum/WhiteSurDarkDolphin"
  cp -rf "$REPO_DIR/configs/kvantum/WhiteSurDark" "$HOME/.config/Kvantum/"
  cp -rf "$REPO_DIR/configs/kvantum/WhiteSurDarkDolphin" "$HOME/.config/Kvantum/"
  cp -f "$REPO_DIR/configs/gtk-3.0/"* "$HOME/.config/gtk-3.0/"
  cp -f "$REPO_DIR/configs/gtk-4.0/"* "$HOME/.config/gtk-4.0/"
  cp -f "$REPO_DIR/configs/gtkrc-2.0" "$HOME/.gtkrc-2.0"
  cp -f "$REPO_DIR/configs/xsettingsd/xsettingsd.conf" "$HOME/.config/xsettingsd/"
  cp -f "$REPO_DIR/configs/alacritty/alacritty.toml" "$HOME/.config/alacritty/"
  cp -f "$REPO_DIR/configs/zed/themes/smooth-smoked-glass.json" "$HOME/.config/zed/themes/"

  # Expand __HOME__ and __ACTIVITY_ID__ safely (handles |, &, \ in $HOME)
  EXISTING_ACTIVITY_ID="$(sed -n 's/^activityId=\([0-9a-fA-F-]\+\)$/\1/p' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | head -n 1 || true)"
  python3 - "$REPO_DIR" "$HOME" "$EXISTING_ACTIVITY_ID" <<'PY'
import sys
from pathlib import Path
repo, home, act = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
pairs = [
    ("configs/kde/kdeglobals", ".config/kdeglobals"),
    ("configs/kde/plasmarc", ".config/plasmarc"),
    ("configs/kde/plasmashellrc", ".config/plasmashellrc"),
    ("configs/kde/plasma-org.kde.plasma.desktop-appletsrc", ".config/plasma-org.kde.plasma.desktop-appletsrc"),
    ("configs/kde/dolphinrc", ".config/dolphinrc"),
    ("configs/kde/arkrc", ".config/arkrc"),
    ("configs/kde/kscreenlockerrc", ".config/kscreenlockerrc"),
    ("configs/kde/spectaclerc", ".config/spectaclerc"),
    ("configs/kde/baloofileinformationrc", ".config/baloofileinformationrc"),
    ("configs/dolphin/user-places.xbel.template", ".local/share/user-places.xbel"),
]
for src_rel, dst_rel in pairs:
    txt = (repo / src_rel).read_text(encoding="utf-8")
    txt = txt.replace("__HOME__", home).replace("__ACTIVITY_ID__", act)
    (Path(home) / dst_rel).write_text(txt, encoding="utf-8")
PY

  # Don't pin optional helium.desktop if not installed
  if [ ! -f /usr/share/applications/helium.desktop ] && [ ! -f "$HOME/.local/share/applications/helium.desktop" ]; then
    kwriteconfig6 --file "$HOME/.config/kdeglobals" --group General --key BrowserApplication --delete
  fi

  # Preserve existing Touchpad Libinput sections while setting cursor theme/size
  kwriteconfig6 --file "$HOME/.config/kcminputrc" --group Mouse --key cursorTheme breeze_cursors
  kwriteconfig6 --file "$HOME/.config/kcminputrc" --group Mouse --key cursorSize 24

  # Apply scale to GTK/XSettings
  sed -i "s/^gtk-xft-dpi=.*/gtk-xft-dpi=$XFT_DPI/" "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"
  sed -i "s|^Gdk/UnscaledDPI .*|Gdk/UnscaledDPI $XFT_DPI|" "$HOME/.config/xsettingsd/xsettingsd.conf"

  # Merge kwinrc.snippet via kwriteconfig6 (preserves existing [Desktops]/[Tiling] UUIDs!)
  python3 - "$REPO_DIR/configs/kde/kwinrc.snippet" "$HOME/.config/kwinrc" "$SCALE" <<'PY'
import configparser, subprocess, sys
src, dst, scale = sys.argv[1], sys.argv[2], sys.argv[3]
cp = configparser.RawConfigParser(); cp.optionxform = str
cp.read(src)
for sec in cp.sections():
    for k, v in cp.items(sec):
        v = v.replace("__SCALE__", scale)
        subprocess.run(["kwriteconfig6", "--file", dst, "--group", sec, "--key", k, v], check=True)
PY

  # Only create Zed settings.json if absent (never overwrite user's personal Zed config)
  if [ ! -f "$HOME/.config/zed/settings.json" ]; then
    cp "$REPO_DIR/configs/zed/settings.example.json" "$HOME/.config/zed/settings.json"
  fi
fi

# 5. Build dark-adapted MacTahoe-dark icon theme & monogram avatar
if [ "$SKIP_ICONS" -eq 0 ]; then
  echo "[5/7] Building standalone dark-adapted MacTahoe-dark..."
  run bash "$REPO_DIR/icons/apply-mactahoe-dark.sh"
else
  echo "[5/7] Skipping icon build (--skip-icons)"
fi
echo "[6/7] Generating monogram avatar & syncing GTK/GNOME settings..."
run install -d "$HOME/.local/bin"
run install -m 0755 "$REPO_DIR/scripts/smooth-recolor" "$HOME/.local/bin/smooth-recolor"
# Installed configs are the blue baseline, so any previous accent state is stale.
if [ "$DRY_RUN" -eq 0 ]; then
  rm -f "$HOME/.config/smooth-theme/state.json" "$HOME/.config/smooth-theme/graphite-slots.json"
else
  echo "[dry-run] rm -f $HOME/.config/smooth-theme/state.json $HOME/.config/smooth-theme/graphite-slots.json"
fi
if [ -n "$INITIALS" ]; then
  run python3 "$REPO_DIR/scripts/generate-avatar.py" --initials "$INITIALS"
else
  run python3 "$REPO_DIR/scripts/generate-avatar.py"
fi

if [ "$DRY_RUN" -eq 0 ]; then
  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' || true
    gsettings set org.gnome.desktop.interface gtk-theme 'Breeze-Dark' || true
    gsettings set org.gnome.desktop.interface icon-theme 'MacTahoe-dark' || true
    gsettings set org.gnome.desktop.interface cursor-theme 'breeze_cursors' || true
    gsettings set org.gnome.desktop.interface cursor-size 24 || true
    gsettings set org.gnome.desktop.interface enable-animations true || true
    gsettings set org.gnome.desktop.interface font-name 'Inter 10' || true
    gsettings set org.gnome.desktop.interface document-font-name 'Inter 10' || true
    gsettings set org.gnome.desktop.interface monospace-font-name 'Hack 10' || true
    gsettings set org.gnome.desktop.interface accent-color 'blue' || true
  fi
  rm -rf "$HOME/.cache/plasma"* "$HOME/.cache/icon-cache.kcache" "$HOME/.cache/ksycoca6"* "$HOME/.cache/kwinsession.kcache"
  kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
  pkill -HUP -x xsettingsd >/dev/null 2>&1 || true
  busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 0 0 >/dev/null 2>&1 || true
  busctl --user emit /KWin org.kde.KWin reloadConfig >/dev/null 2>&1 || true
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  systemctl --user start plasma-plasmashell.service
fi

if [ -n "$ACCENT_ARG" ]; then
  if [ "$DRY_RUN" -eq 0 ]; then
    # Poll Plasma readiness instead of a blind sleep
    for _ in $(seq 1 40); do
      if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "print('ready')" >/dev/null 2>&1; then
        break
      fi
      sleep 0.25
    done
  fi
  run "$HOME/.local/bin/smooth-recolor" --accent "$ACCENT_ARG"
fi

echo "[7/7] Done!"
echo "Change accent anytime with: smooth-recolor --preset indigo  (or --accent '#6d7cff')"
echo "IMPORTANT: Log out and log back in once so kwin_wayland reloads the MacTahoe-dark icon cache for app-opening animations."
echo "Your previous configs were saved to: $BACKUP_DIR"

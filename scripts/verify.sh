#!/usr/bin/env bash
set -euo pipefail

EXIT_CODE=0

echo "=== Packages / Orphans ==="
ORPHANS="$(pacman -Qdt || true)"
echo "Orphans: ${ORPHANS:-none}"
[ -n "$ORPHANS" ] && EXIT_CODE=1

echo "=== Loaded KWin Effects ==="
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects 2>/dev/null | tr '\n' ' '; echo

echo "=== KWin / Klassy / Dolphin Seam Parity ==="
grep -E "^(CornerRadius|Saturation|Contrast|Brightness|Size|InactiveCornerRadius|fadingpopupsEnabled|WindowClasses)=" "$HOME/.config/kwinrc" 2>/dev/null || true
grep -E "^(TitleBarOpacityActive|TitleBarOpacityInactive|OpaqueMaximizedTitleBars|MatchTitleBarToApplicationColor|WindowCornerRadius|AnimationsEnabled|AnimationsSpeedRelativeSystem|NegativeCloseBackgroundHoverPressInactive)=" "$HOME/.config/klassy/klassyrc" 2>/dev/null || true
grep -E "^reduce_window_opacity=" "$HOME/.config/Kvantum/WhiteSurDark/WhiteSurDark.kvconfig" "$HOME/.config/Kvantum/WhiteSurDarkDolphin/WhiteSurDarkDolphin.kvconfig" 2>/dev/null || true

echo "=== Active Themes & DPI ==="
grep -E "^(Theme|ColorScheme|widgetStyle)=" "$HOME/.config/kdeglobals" 2>/dev/null || true
grep -E "gtk-theme-name|gtk-icon-theme-name|gtk-font-name|gtk-cursor-theme|gtk-xft-dpi" "$HOME/.config/gtk-3.0/settings.ini" 2>/dev/null || true
grep -E "gtk-xft-dpi" "$HOME/.config/gtk-4.0/settings.ini" 2>/dev/null || true
grep -E "Gdk/UnscaledDPI" "$HOME/.config/xsettingsd/xsettingsd.conf" 2>/dev/null || true
if command -v gsettings >/dev/null 2>&1; then
  echo "gsettings color-scheme=$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null) accent-color=$(gsettings get org.gnome.desktop.interface accent-color 2>/dev/null)"
fi

echo "=== Accent Color ==="
RECOLOR_HOME="$HOME/.local/bin/smooth-recolor"
RECOLOR_REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/smooth-recolor"
if [ -x "$RECOLOR_REPO" ]; then
  if [ -x "$RECOLOR_HOME" ] && ! cmp -s "$RECOLOR_REPO" "$RECOLOR_HOME"; then
    echo "WARNING: $RECOLOR_HOME differs from repo scripts/smooth-recolor (using repo copy)"
  fi
  "$RECOLOR_REPO" --verify || EXIT_CODE=1
elif [ -x "$RECOLOR_HOME" ]; then
  "$RECOLOR_HOME" --verify || EXIT_CODE=1
else
  echo "smooth-recolor not found"
  EXIT_CODE=1
fi

echo "=== Broken Icon Symlinks ==="
BROKEN="$(find "$HOME/.local/share/icons" -xtype l 2>/dev/null | wc -l)"
echo "Count: $BROKEN"
[ "$BROKEN" -ne 0 ] && EXIT_CODE=1

echo "=== Active plasmashell Logs ==="
PID="$(pgrep -nx plasmashell || true)"
if [ -n "$PID" ]; then
  journalctl --user -b _PID="$PID" --no-pager | tail -n 15
else
  echo "plasmashell not running"
fi

echo "=== Failed User Units ==="
systemctl --user --failed --no-pager || true

echo "=== Memory (PSS/RSS) ==="
for proc in kwin_wayland plasmashell dolphin systemsettings alacritty zed; do
  p="$(pgrep -nx "$proc" || true)"
  if [ -n "$p" ]; then
    if [ -r "/proc/$p/smaps_rollup" ] && awk -v name="$proc" -v pid="$p" '/^Pss:/{pss=$2}/^Rss:/{rss=$2}/^SwapPss:/{sw=$2} END{printf "%s (pid %s): PSS=%.1f MiB, RSS=%.1f MiB, SwapPss=%.1f MiB\n", name, pid, pss/1024, rss/1024, sw/1024}' "/proc/$p/smaps_rollup" 2>/dev/null; then
      :
    else
      ps -p "$p" -o comm=,pid=,rss=,pcpu=,etime=,time= | awk '{printf "%s (pid %s): RSS=%.1f MiB, CPU=%s%%, elapsed=%s, time=%s\n", $1, $2, $3/1024, $4, $5, $6}'
    fi
  fi
done

exit "$EXIT_CODE"

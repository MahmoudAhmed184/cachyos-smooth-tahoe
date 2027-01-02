#!/usr/bin/env bash
set -euo pipefail

# Builds a standalone ~/.local/share/icons/MacTahoe-dark theme directly from
# upstream vinceliuice/MacTahoe-icon-theme, then overlays dark app plates,
# unifies fixed-size shadows across 16-64 px, registers mimes/24, preserves
# the monochrome #F2F2F2 Kickoff icon, and harmonizes ColorScheme-Highlight
# folder SVGs to the blue (#0091FF) baseline.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CUSTOM_DIR="$REPO_DIR/icons/custom-apps"
TARGET="$HOME/.local/share/icons/MacTahoe-dark"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "[1/5] Cloning vinceliuice/MacTahoe-icon-theme (shallow)..."
git clone --depth 1 https://github.com/vinceliuice/MacTahoe-icon-theme.git "$TMP/src"

echo "[2/5] Installing upstream theme into staging dir and building standalone MacTahoe-dark..."
mkdir -p "$TMP/stage"
(cd "$TMP/src" && ./install.sh -d "$TMP/stage")

python3 - "$TMP/stage" "$TARGET" <<'PY'
import os, shutil, sys

stage, target = sys.argv[1], sys.argv[2]
base = os.path.join(stage, "MacTahoe")
dark = os.path.join(stage, "MacTahoe-dark")

if os.path.exists(target):
    shutil.rmtree(target)
shutil.copytree(base, target, symlinks=True)

# Overlay real non-symlink dark-variant overrides without copying broken ../MacTahoe links
for root, dirs, files in os.walk(dark):
    rel = os.path.relpath(root, dark)
    dst_root = target if rel == "." else os.path.join(target, rel)
    os.makedirs(dst_root, exist_ok=True)
    for d in list(dirs):
        src_d = os.path.join(root, d)
        if os.path.islink(src_d):
            tgt = os.readlink(src_d)
            if "MacTahoe" in tgt:
                dirs.remove(d)
                continue
    for fn in files:
        src_f = os.path.join(root, fn)
        dst_f = os.path.join(dst_root, fn)
        if os.path.islink(src_f):
            tgt = os.readlink(src_f)
            if "MacTahoe" in tgt:
                continue
            if os.path.lexists(dst_f):
                os.unlink(dst_f)
            os.symlink(tgt, dst_f)
        else:
            if os.path.lexists(dst_f):
                os.unlink(dst_f)
            shutil.copy2(src_f, dst_f)

# Strip duplicate cursor themes (keep stock breeze_cursors SVG crisp at fractional scale)
for cur in ("cursors", "cursors_scalable"):
    cp = os.path.join(target, cur)
    if os.path.lexists(cp):
        if os.path.islink(cp) or os.path.isfile(cp):
            os.unlink(cp)
        else:
            shutil.rmtree(cp)
PY

echo "[3/5] Applying dark app plates, monochrome Kickoff icon, symlinks, and index.theme updates..."
cp -f --remove-destination "$CUSTOM_DIR/"*.svg "$TARGET/apps/scalable/"

sym() {
  local src="$1" dst="$2"
  rm -f "$dst"
  ln -s "$src" "$dst"
}

APPS="$TARGET/apps/scalable"
sym "alacritty.svg"                "$APPS/Alacritty.svg"
sym "preferences-system-users.svg" "$APPS/yast-users.svg"
sym "preferences-system-users.svg" "$APPS/system-users.svg"
sym "preferences-system-users.svg" "$APPS/cs-user.svg"
sym "preferences-system.svg"       "$APPS/preferences.svg"
sym "org.kde.haruna.svg"           "$APPS/haruna.svg"
sym "vkcube.svg"                   "$APPS/vkcubepp.svg"
sym "t3code-nightly.svg"           "$APPS/com.t3tools.T3Code.svg"
sym "t3code-nightly.svg"           "$APPS/com.t3tools.t3code.svg"
sym "ark.svg"                      "$APPS/utilities-file-archiver.svg"
sym "ark.svg"                      "$APPS/org.kde.ark.svg"
sym "../../apps/scalable/input-gaming.svg" "$TARGET/devices/scalable/input-gaming.svg"

# Fix fixed-size shadows so every visible app resolves identically across 16-64 px
sym "../scalable/preferences-system.svg"          "$TARGET/apps/22/preferences-system.svg"
sym "../scalable/preferences-system.svg"          "$TARGET/apps/22/preferences.svg"
sym "../../apps/scalable/preferences-system.svg"  "$TARGET/actions/16/preferences-system.svg"
sym "../../apps/scalable/preferences-system.svg"  "$TARGET/preferences/32/preferences-system.svg"
sym "../../apps/scalable/preferences-system.svg"  "$TARGET/preferences/32/preferences.svg"
sym "../scalable/preferences-system-users.svg"    "$TARGET/apps/22/preferences-system-users.svg"
sym "../scalable/preferences-system-users.svg"    "$TARGET/apps/22/yast-users.svg"
sym "../scalable/preferences-system-users.svg"    "$TARGET/apps/22/system-users.svg"
sym "../../apps/scalable/preferences-system-users.svg" "$TARGET/preferences/32/preferences-system-users.svg"
sym "../../apps/scalable/preferences-system-users.svg" "$TARGET/preferences/32/yast-users.svg"
sym "../../apps/scalable/preferences-system-users.svg" "$TARGET/preferences/32/system-users.svg"
sym "../scalable/kvantum.svg"                     "$TARGET/apps/22/kvantum.svg"
sym "../../apps/scalable/kvantum.svg"             "$TARGET/preferences/32/kvantum.svg"
sym "../scalable/preferences-desktop-emoticons.svg" "$TARGET/apps/22/preferences-desktop-emoticons.svg"
sym "../../apps/scalable/preferences-desktop-emoticons.svg" "$TARGET/preferences/32/preferences-desktop-emoticons.svg"
sym "../scalable/file-manager.svg"                "$TARGET/apps/22/system-file-manager.svg"
sym "../../apps/scalable/input-gaming.svg"        "$TARGET/devices/16/input-gaming.svg"
sym "../../apps/scalable/input-gaming.svg"        "$TARGET/devices/22/input-gaming.svg"
sym "../../apps/scalable/input-gaming.svg"        "$TARGET/devices/24/input-gaming.svg"
sym "../scalable/wine.svg"                        "$TARGET/apps/22/wine.svg"
sym "../scalable/start-here-cachyos.svg"          "$TARGET/apps/16/start-here-cachyos.svg"
sym "../scalable/start-here-cachyos.svg"          "$TARGET/apps/22/start-here-cachyos.svg"
sym "../scalable/start-here-cachyos.svg"          "$TARGET/apps/32/start-here-cachyos.svg"
sym "../scalable/ark.svg"                         "$TARGET/apps/22/ark.svg"
sym "../scalable/ark.svg"                         "$TARGET/apps/22/utilities-file-archiver.svg"
sym "../scalable/ark.svg"                         "$TARGET/apps/22/org.kde.ark.svg"
if [ -d "$TARGET/apps/32" ]; then
  sym "../scalable/ark.svg"                       "$TARGET/apps/32/ark.svg"
  sym "../scalable/ark.svg"                       "$TARGET/apps/32/utilities-file-archiver.svg"
  sym "../scalable/ark.svg"                       "$TARGET/apps/32/org.kde.ark.svg"
fi
if [ -d "$TARGET/apps/48" ]; then
  sym "../scalable/ark.svg"                       "$TARGET/apps/48/ark.svg"
  sym "../scalable/ark.svg"                       "$TARGET/apps/48/utilities-file-archiver.svg"
  sym "../scalable/ark.svg"                       "$TARGET/apps/48/org.kde.ark.svg"
fi
if [ -d "$TARGET/devices/32" ]; then
  sym "../../apps/scalable/input-gaming.svg"      "$TARGET/devices/32/input-gaming.svg"
fi

echo "[4/5] Harmonizing viewBox, index.theme, and ColorScheme-Highlight folders..."
python3 - "$TARGET" <<'PY'
import os, re, sys, xml.etree.ElementTree as ET

target = sys.argv[1]

# Set Inherits + register mimes/24 & mimes@2x/24
idx_p = os.path.join(target, "index.theme")
idx = open(idx_p, "r", encoding="utf-8").read()
idx = re.sub(r'^Inherits=.*$', 'Inherits=breeze-dark,hicolor', idx, flags=re.M)
if "mimes/24" not in idx:
    idx = idx.replace("mimes/22,", "mimes/22,mimes/24,")
    idx = idx.replace("mimes@2x/22,", "mimes@2x/22,mimes@2x/24,")
    idx += "\n[mimes/24]\nContext=MimeTypes\nSize=24\nType=Fixed\n\n[mimes@2x/24]\nContext=MimeTypes\nScale=2\nSize=24\nType=Fixed\n"
open(idx_p, "w", encoding="utf-8").write(idx)

# Ensure viewBox on org.kde.haruna.svg
hp = os.path.join(target, "apps/scalable/org.kde.haruna.svg")
if os.path.exists(hp):
    t = open(hp, "r", encoding="utf-8").read()
    m = re.search(r'<svg\b([^>]*)>', t)
    if m and "viewBox=" not in m.group(1):
        t = t[:m.start()] + m.group(0)[:-1] + ' viewBox="0 0 64 64">' + t[m.end():]
        ET.fromstring(t.encode("utf-8"))
        open(hp, "w", encoding="utf-8").write(t)

# Harmonize ColorScheme-Highlight folder SVGs to exact blue (#0091FF) baseline gradients
pdir = os.path.join(target, "places/scalable")
for fn in sorted(os.listdir(pdir)):
    if not fn.startswith("folder") or not fn.endswith(".svg"):
        continue
    fp = os.path.join(pdir, fn)
    if os.path.islink(fp):
        continue
    txt = open(fp, "r", encoding="utf-8").read()
    if "ColorScheme-Highlight" in txt and 'fill="currentColor"' in txt:
        ET.register_namespace("", "http://www.w3.org/2000/svg")
        ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
        tree = ET.fromstring(txt.encode("utf-8"))
        defs = tree.find("{http://www.w3.org/2000/svg}defs")
        if defs is None:
            defs = ET.Element("{http://www.w3.org/2000/svg}defs")
            tree.insert(0, defs)
        for gxml in (
            '<linearGradient xmlns="http://www.w3.org/2000/svg" id="mtBack" x1="32" x2="32" y1="9" y2="22" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#7cc1ea"/><stop offset="1" stop-color="#56a1d3"/></linearGradient>',
            '<linearGradient xmlns="http://www.w3.org/2000/svg" id="mtFront" x1="32" x2="32" y1="17" y2="55" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#88ccf2"/><stop offset="1" stop-color="#67b1de"/></linearGradient>',
        ):
            defs.append(ET.fromstring(gxml))
        targets = [el for el in tree.iter() if el.get("fill") == "currentColor" and ("ColorScheme-Highlight" in el.get("class", "") or el.tag.split("}")[-1] in ("path", "rect"))]
        for i, el in enumerate(targets):
            tag = el.tag.split("}")[-1]
            # First highlight shape (back tab) uses mtBack; front flap (rect or later shape) uses mtFront
            is_front = tag == "rect" or (len(targets) >= 2 and i == len(targets) - 1)
            el.set("fill", "url(#mtFront)" if is_front else "url(#mtBack)")
        open(fp, "w", encoding="utf-8").write(ET.tostring(tree, encoding="unicode"))

# Add missing viewBox on colored *-folder-open.svg and strip unused id="b" cyan gradient from folder-open.svg
for fn in sorted(os.listdir(pdir)):
    if not fn.endswith("-folder-open.svg"):
        continue
    fp = os.path.join(pdir, fn)
    if os.path.islink(fp):
        continue
    txt = open(fp, "r", encoding="utf-8").read()
    m = re.search(r'<svg\b([^>]*)>', txt)
    if m and "viewBox=" not in m.group(1):
        txt = txt[:m.start()] + m.group(0)[:-1] + ' viewBox="0 0 64 64">' + txt[m.end():]
    if fn == "folder-open.svg":
        txt = re.sub(r'<linearGradient[^>]*id="b"[^>]*>.*?</linearGradient>', '', txt, flags=re.S)
    else:
        txt = re.sub(r'<linearGradient[^>]*id="a"[^>]*>.*?</linearGradient>', '', txt, flags=re.S)
    ET.fromstring(txt.encode("utf-8"))
    open(fp, "w", encoding="utf-8").write(txt)
PY

echo "[5/5] Updating icon cache and checking symlinks..."
broken="$(find "$TARGET" -xtype l | wc -l)"
if [ "$broken" -ne 0 ]; then
  echo "ERROR: $broken broken symlinks in $TARGET" >&2
  exit 1
fi
gtk-update-icon-cache -f -t "$TARGET"
echo "Done: $TARGET (broken symlinks: $broken)"
